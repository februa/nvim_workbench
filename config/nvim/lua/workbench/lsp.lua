local python_environment = vim.env.NVIM_WORKBENCH_PYTHON_ENV
local python_settings = {
  analysis = {
    typeCheckingMode = "basic",
  },
}

if python_environment and python_environment ~= "" then
  -- Pyright uses this path to locate site-packages. The interpreter may be a
  -- macOS binary: the Dockerized language server only performs static analysis.
  python_settings.pythonPath = python_environment .. "/bin/python"
  vim.g.workbench_python_env = python_environment
end

local servers = {
  clangd = {},
  lua_ls = {
    settings = {
      Lua = {
        runtime = { version = "LuaJIT" },
        workspace = { library = vim.api.nvim_get_runtime_file("", true) },
        telemetry = { enable = false },
      },
    },
  },
  pyright = {
    settings = {
      python = python_settings,
    },
  },
}

for name, config in pairs(servers) do
  vim.lsp.config(name, config)
end
vim.lsp.enable(vim.tbl_keys(servers))

vim.api.nvim_create_user_command("WorkbenchPython", function()
  if vim.g.workbench_python_env then
    vim.notify("Pyright project environment: " .. vim.g.workbench_python_env, vim.log.levels.INFO)
  else
    vim.notify("Pyright project environment: none (run uv sync or set NVIM_WORKBENCH_PYTHON_ENV)", vim.log.levels.WARN)
  end
end, { desc = "Show the Python environment used for static analysis" })

vim.api.nvim_create_user_command("WorkbenchPythonRestart", function()
  local python_buffers = {}
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(bufnr) and vim.bo[bufnr].filetype == "python" then
      table.insert(python_buffers, bufnr)
    end
  end

  vim.lsp.enable("pyright", false)
  vim.lsp.enable("pyright", true)
  for _, bufnr in ipairs(python_buffers) do
    vim.api.nvim_exec_autocmds("FileType", { buffer = bufnr })
  end
  vim.notify("Pyright restarted for loaded Python buffers", vim.log.levels.INFO)
end, { desc = "Restart Pyright after the project environment changes" })

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(event)
    local map = function(keys, func, desc)
      vim.keymap.set("n", keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
    end

    map("gd", vim.lsp.buf.definition, "Go to definition")
    map("gr", vim.lsp.buf.references, "References")
    map("gI", vim.lsp.buf.implementation, "Go to implementation")
    map("K", vim.lsp.buf.hover, "Hover documentation")
    map("<leader>rn", vim.lsp.buf.rename, "Rename")
    map("<leader>ca", vim.lsp.buf.code_action, "Code action")

    local client = vim.lsp.get_client_by_id(event.data.client_id)
    if client and client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, event.buf, { autotrigger = true })
    end
  end,
})

local signature_group = vim.api.nvim_create_augroup("WorkbenchSignatureHelp", { clear = true })
local signature_context = {}

local function argument_start()
  return vim.fn.searchpairpos("(", "", ")", "bnW", function()
    -- Parentheses in strings/comments do not delimit function arguments.
    local node = vim.treesitter.get_node({ ignore_injections = false })
    while node do
      if node:type():find("string") or node:type():find("comment") then return 1 end
      node = node:parent()
    end
    return 0
  end, 0, 50)
end

local function show_signature()
  local bufnr = vim.api.nvim_get_current_buf()
  local start = argument_start()
  signature_context[bufnr] = start[1] > 0 and {
    start = start,
    tick = vim.api.nvim_buf_get_changedtick(bufnr),
    position = vim.api.nvim_win_get_cursor(0),
    revision = 0,
  } or nil
  vim.lsp.buf.signature_help({
    focusable = false, border = "rounded", silent = true,
    close_events = { "InsertLeave", "BufLeave", "CursorMoved" },
  })
end

vim.api.nvim_create_autocmd("CursorMovedI", {
  group = signature_group,
  callback = function(event)
    local context = signature_context[event.buf]
    if not context then return end
    if vim.deep_equal(argument_start(), context.start) then
      local tick = vim.api.nvim_buf_get_changedtick(event.buf)
      local position = vim.api.nvim_win_get_cursor(0)
      local moved = not vim.deep_equal(position, context.position)
      local edited = tick ~= context.tick
      if not moved and not edited then return end
      context.tick, context.position = tick, position
      context.revision = context.revision + 1
      -- Typing keeps the current hint; cursor-only movement refreshes it.
      if edited then return end
      local revision = context.revision
      vim.defer_fn(function()
        if signature_context[event.buf] == context and context.revision == revision
          and vim.api.nvim_get_current_buf() == event.buf
          and vim.api.nvim_get_mode().mode == "i"
          and vim.api.nvim_buf_get_changedtick(event.buf) == tick
          and vim.deep_equal(vim.api.nvim_win_get_cursor(0), position) then
          show_signature()
        end
      end, 100)
      return
    end
    signature_context[event.buf] = nil
    local win = vim.b[event.buf].lsp_floating_preview
    if win and vim.api.nvim_win_is_valid(win)
      and vim.w[win]["textDocument/signatureHelp"] then
      vim.api.nvim_win_close(win, true)
    end
  end,
})

vim.api.nvim_create_autocmd({ "InsertLeave", "BufLeave", "BufWipeout" }, {
  group = signature_group,
  callback = function(event) signature_context[event.buf] = nil end,
})

-- Ask after the trigger character has been inserted so the server sees it.
vim.api.nvim_create_autocmd("InsertCharPre", {
  group = signature_group,
  callback = function(event)
    local char = vim.v.char
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = event.buf, method = "textDocument/signatureHelp" })) do
      local provider = client.server_capabilities.signatureHelpProvider
      if provider and vim.tbl_contains(provider.triggerCharacters or {}, char) then
        vim.schedule(function()
          if vim.api.nvim_get_current_buf() == event.buf and vim.api.nvim_get_mode().mode == "i" then
            show_signature()
          end
        end)
        break
      end
    end
  end,
})
