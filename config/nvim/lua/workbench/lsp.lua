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
