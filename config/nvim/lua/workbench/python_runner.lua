local M = {}
local runs = {}

function M.run()
  local tab = vim.api.nvim_get_current_tabpage()
  local state = runs[tab] or {}
  runs[tab] = state
  local source = vim.api.nvim_get_current_buf()
  if source == state.buffer then source = state.source end
  if not source or not vim.api.nvim_buf_is_valid(source) then return end
  local file = vim.api.nvim_buf_get_name(source)
  if file == "" or vim.bo[source].filetype ~= "python" then
    vim.notify("Open a saved Python file to run it", vim.log.levels.WARN)
    return
  end
  if state.job and vim.fn.jobwait({ state.job }, 0)[1] == -1 then
    if not state.window or not vim.api.nvim_win_is_valid(state.window) then
      vim.cmd("botright 12new")
      state.window = vim.api.nvim_get_current_win()
      vim.api.nvim_win_set_buf(state.window, state.buffer)
    else
      vim.api.nvim_set_current_win(state.window)
    end
    vim.cmd.startinsert()
    vim.notify("Python is still running; use Ctrl+C in its terminal to interrupt", vim.log.levels.INFO)
    return
  end

  local root = vim.fs.root(file, "uv.lock") or vim.fs.root(file, "pyproject.toml")
    or vim.fs.root(file, ".git") or vim.fs.dirname(file)
  local environment = vim.env.NVIM_WORKBENCH_PYTHON_ENV
  if not environment or environment == "" then
    if vim.fn.isdirectory(root .. "/.venv") == 1 then environment = root .. "/.venv" end
  end
  local python = environment and environment ~= "" and (environment .. "/bin/python")
    or vim.fn.exepath("python3")
  if python == "" or vim.fn.executable(python) ~= 1 then
    vim.notify("Python interpreter is not executable: " .. python, vim.log.levels.ERROR)
    return
  end
  local saved, err = pcall(vim.api.nvim_buf_call, source, function() vim.cmd.update() end)
  if not saved then
    vim.notify("Could not save Python file: " .. tostring(err), vim.log.levels.ERROR)
    return
  end

  local old_buffer = state.buffer
  if state.window and vim.api.nvim_win_is_valid(state.window) then
    vim.api.nvim_set_current_win(state.window)
  else
    vim.cmd("botright 12new")
    state.window = vim.api.nvim_get_current_win()
  end
  state.source = source
  state.buffer = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_win_set_buf(state.window, state.buffer)
  if old_buffer and vim.api.nvim_buf_is_valid(old_buffer) then
    vim.api.nvim_buf_delete(old_buffer, { force = true })
  end
  vim.bo[state.buffer].bufhidden = "hide"
  vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = state.buffer, desc = "Hide Python output" })
  -- Pass argv directly: filenames and interpreter paths may contain spaces.
  state.job = vim.fn.jobstart({ python, "-u", file }, { term = true, cwd = root })
  if state.job <= 0 then
    vim.notify("Could not start Python", vim.log.levels.ERROR)
    return
  end
  vim.cmd.startinsert()
end

return M
