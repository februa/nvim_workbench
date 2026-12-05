vim.opt.rtp:prepend(vim.fn.getcwd() .. '/config/nvim')
vim.o.columns = 300
local root = vim.fn.tempname() .. ' python project'
vim.fn.mkdir(root .. '/.venv/bin', 'p')
root = assert(vim.uv.fs_realpath(root))
assert(vim.uv.fs_symlink(vim.fn.exepath('python3'), root .. '/.venv/bin/python'))
vim.fn.writefile({}, root .. '/pyproject.toml')
local file = root .. '/main program.py'
vim.fn.writefile({
  'import os, sys',
  'print("PYTHON=" + sys.executable)',
  'print("CWD=" + os.getcwd())',
  'print("ERROR OUTPUT", file=sys.stderr)',
  'print("READY", flush=True)',
  'print("INPUT=" + input())',
}, file)
vim.env.NVIM_WORKBENCH_PYTHON_ENV = root .. '/.venv'
vim.cmd.edit(vim.fn.fnameescape(file))
vim.bo.filetype = 'python'
local source = vim.api.nvim_get_current_buf()
local runner = require('workbench.python_runner')
runner.run()
local terminal = vim.api.nvim_get_current_buf()
local window = vim.api.nvim_get_current_win()
local job = vim.b.terminal_job_id
local function output()
  return table.concat(vim.api.nvim_buf_get_lines(terminal, 0, -1, false), '\n')
end
assert(vim.wait(5000, function() return output():find('READY', 1, true) end, 20))
assert(output():find('PYTHON=' .. root .. '/.venv/bin/python', 1, true))
assert(output():find('CWD=' .. root, 1, true))
assert(output():find('ERROR OUTPUT', 1, true))
runner.run()
assert(vim.b.terminal_job_id == job, 'must not start a second process while running')
vim.fn.chansend(job, 'hello\n')
assert(vim.wait(5000, function() return vim.fn.jobwait({job}, 0)[1] ~= -1 end, 20))
assert(vim.wait(1000, function() return output():find('INPUT=hello', 1, true) end, 20))
-- Modified source is saved before rerunning, and the result window is reused.
vim.api.nvim_buf_set_lines(source, 0, -1, false, {'print("SECOND RUN")'})
vim.env.NVIM_WORKBENCH_PYTHON_ENV = nil
runner.run()
assert(vim.api.nvim_get_current_win() == window, 'result window should be reused')
terminal = vim.api.nvim_get_current_buf()
job = vim.b.terminal_job_id
assert(vim.wait(5000, function() return vim.fn.jobwait({job}, 0)[1] ~= -1 end, 20))
assert(vim.wait(1000, function() return output():find('SECOND RUN', 1, true) end, 20))
assert(vim.fn.readfile(file)[1] == 'print("SECOND RUN")', 'modified source should be saved')
vim.fn.delete(root, 'rf')
print('Python runner: environment, cwd, stdout/stderr, input, save, and window reuse OK')
