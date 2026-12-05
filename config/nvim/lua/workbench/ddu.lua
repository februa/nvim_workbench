local M = {}
local capabilities = require("workbench.capabilities")

local function start(config)
  vim.fn["ddu#start"](config)
end

local function map_ui(buffer, mode, lhs, action, params)
  vim.keymap.set(mode, lhs, function()
    if params then
      vim.fn["ddu#ui#do_action"](action, params)
    else
      vim.fn["ddu#ui#do_action"](action)
    end
  end, { buffer = buffer, silent = true })
end

local function setup_ui_keymaps()
  vim.api.nvim_create_autocmd("User", {
    pattern = "Ddu:uiDone",
    callback = function()
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "ddu-ff" then
          vim.wo[win].wrap = true
          vim.wo[win].linebreak = true
        end
      end
    end,
  })
  vim.api.nvim_create_autocmd("FileType", {
    pattern = "ddu-ff",
    callback = function(args)
      vim.keymap.set("n", "<CR>", function()
        if vim.b[args.buf].ddu_ui_name ~= "diagnostics" then
          vim.fn["ddu#ui#do_action"]("itemAction")
          return
        end
        local item = vim.fn["ddu#ui#get_item"]()
        if not item or not item.action or not item.action.bufNr then return end
        vim.fn["ddu#ui_sync_action"]("diagnostics", "itemAction")
        local target_win = vim.api.nvim_get_current_win()
        local target_pos = vim.api.nvim_win_get_cursor(target_win)
        -- Finish the jump and pending UI events before opening the float.
        vim.defer_fn(function()
          if vim.api.nvim_get_current_win() ~= target_win
            or vim.api.nvim_get_current_buf() ~= item.action.bufNr
            or not vim.deep_equal(vim.api.nvim_win_get_cursor(target_win), target_pos) then return end
          local _, float_win = vim.diagnostic.open_float({
            scope = "line", focus = false, border = "rounded",
            close_events = { "InsertEnter", "BufLeave" },
          })
          if not float_win then return end
          -- A queued CursorMoved from the jump must not immediately close it.
          local autocmd
          autocmd = vim.api.nvim_create_autocmd("CursorMoved", {
            callback = function()
              if not vim.api.nvim_win_is_valid(float_win) then
                vim.api.nvim_del_autocmd(autocmd)
              elseif vim.api.nvim_get_current_win() == target_win
                and not vim.deep_equal(vim.api.nvim_win_get_cursor(target_win), target_pos) then
                vim.api.nvim_win_close(float_win, true)
                vim.api.nvim_del_autocmd(autocmd)
              end
            end,
          })
        end, 50)
      end, { buffer = args.buf, silent = true, desc = "Open item and show diagnostic details" })
      map_ui(args.buf, "n", "<Space>", "toggleSelectItem")
      map_ui(args.buf, "n", "i", "openFilterWindow")
      map_ui(args.buf, "n", "p", "preview")
      map_ui(args.buf, "n", "q", "quit")
    end,
  })

  vim.api.nvim_create_autocmd("FileType", {
    pattern = "ddu-ff-filter",
    callback = function(args)
      map_ui(args.buf, "i", "<CR>", "closeFilterWindow")
      map_ui(args.buf, { "i", "n" }, "<C-c>", "quit")
    end,
  })

  vim.api.nvim_create_autocmd("FileType", {
    pattern = "ddu-filer",
    callback = function(args)
      map_ui(args.buf, "n", "<CR>", "itemAction", { name = "open" })
      map_ui(args.buf, "n", "l", "expandItem", { mode = "toggle" })
      map_ui(args.buf, "n", "h", "itemAction", { name = "narrow", params = { path = ".." } })
      map_ui(args.buf, "n", "q", "quit")
    end,
  })
end

function M.setup()
  setup_ui_keymaps()

  vim.api.nvim_create_autocmd("User", {
    pattern = "DenopsReady",
    once = true,
    callback = function()
      vim.fn["ddu#custom#patch_global"]({
        ui = "ff",
        uiParams = {
          ff = {
            split = "horizontal",
            splitDirection = "botright",
            winHeight = 15,
            prompt = ">>> ",
            previewSplit = "vertical",
            autoAction = { name = "preview" },
            autoResize = true,
          },
        },
        sourceOptions = {
          _ = {
            matchers = { "matcher_substring" },
            ignoreCase = true,
            columns = { capabilities.nerd_font and "icon_filename" or "filename" },
          },
        },
        filterParams = {
          matcher_substring = { highlightMatched = "Search" },
        },
        kindOptions = {
          file = { defaultAction = "open" },
        },
      })
      vim.g.workbench_ddu_column = capabilities.nerd_font and "icon_filename" or "filename"
      vim.g.workbench_ddu_ready = true
    end,
  })

  local opts = { silent = true }
  vim.keymap.set("n", "s<Space>", function()
    local bufnr = vim.api.nvim_get_current_buf()
    local diagnostics = vim.diagnostic.get(bufnr)
    table.sort(diagnostics, function(a, b)
      if a.lnum ~= b.lnum then return a.lnum < b.lnum end
      return a.col < b.col
    end)
    local items = {}
    for _, diagnostic in ipairs(diagnostics) do
      local severity = vim.diagnostic.severity[diagnostic.severity or vim.diagnostic.severity.ERROR]
      local message = diagnostic.message:gsub("%s+", " ")
      table.insert(items, {
        word = string.format("%s %d:%d %s", severity, diagnostic.lnum + 1, diagnostic.col + 1, message),
        action = {
          bufNr = bufnr,
          path = vim.api.nvim_buf_get_name(bufnr),
          lineNr = diagnostic.lnum + 1,
          col = diagnostic.col + 1,
          text = diagnostic.message,
        },
      })
    end
    local max_width = 200
    for _, item in ipairs(items) do
      max_width = math.max(max_width, vim.fn.strdisplaywidth(item.word))
    end
    start({
      name = "diagnostics",
      -- ff otherwise truncates at 200 columns and shrinks to the item count,
      -- hiding wrapped continuation lines when there are few diagnostics.
      uiParams = { ff = {
        maxWidth = max_width, autoResize = false, winHeight = 15,
        autoAction = { name = "" },
      } },
      sources = { { name = "workbench_diagnostics", params = { items = items } } },
      sourceOptions = { workbench_diagnostics = { columns = {} } },
    })
  end, vim.tbl_extend("force", opts, { desc = "Find current buffer diagnostics" }))

  vim.keymap.set("n", "sN", function()
    start({
      name = "files",
      sources = { { name = "file_rec", params = { path = vim.fn.expand("%:p:h") } } },
    })
  end, vim.tbl_extend("force", opts, { desc = "Find files from buffer directory" }))

  vim.keymap.set("n", "s;", function()
    start({ name = "buffers", sources = { { name = "buffer" } } })
  end, vim.tbl_extend("force", opts, { desc = "Find buffers" }))

  vim.keymap.set("n", "sm", function()
    start({
      name = "recent",
      sources = { { name = "buffer" }, { name = "file_old" } },
      uiParams = { ff = { displaySourceName = "short" } },
    })
  end, vim.tbl_extend("force", opts, { desc = "Find buffers and recent files" }))

  vim.keymap.set("n", "s/", function()
    start({ name = "lines", sources = { { name = "line" } } })
  end, vim.tbl_extend("force", opts, { desc = "Find lines" }))

  vim.keymap.set("n", "sg", function()
    vim.ui.input({ prompt = "grep: " }, function(pattern)
      if pattern and pattern ~= "" then
        start({ name = "grep", sources = { { name = "rg", params = { input = pattern } } } })
      end
    end)
  end, vim.tbl_extend("force", opts, { desc = "Search text" }))

  vim.keymap.set("n", "sn", function()
    start({
      name = "filer",
      ui = "filer",
      sources = { { name = "file" } },
      sourceOptions = { file = { path = vim.fn.expand("%:p:h") } },
      uiParams = {
        filer = {
          split = "horizontal",
          splitDirection = "botright",
          winHeight = 15,
          sortTreesFirst = true,
        },
      },
      actionOptions = { narrow = { quit = false } },
    })
  end, vim.tbl_extend("force", opts, { desc = "Open file browser" }))
end

return M
