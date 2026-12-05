-- Run after normal workbench startup, from the repository root.
vim.opt.rtp:prepend(vim.fn.getcwd() .. '/config/nvim')
dofile('config/nvim/lua/workbench/ddu.lua').setup()
assert(vim.wait(20000, function()
  return vim.g.workbench_ddu_ready and vim.fn['denops#plugin#is_loaded']('ddu') == 1
end, 50), 'ddu startup timed out')
local buf = vim.api.nvim_get_current_buf()
vim.api.nvim_buf_set_lines(buf, 0, -1, false, {string.rep(' ', 60), 'next line'})
local message = 'Argument of type "float32" cannot be assigned to parameter "dtype" of type "dtype[Any]" in function "__init__"\n  Type "float32" is not assignable to type "dtype[Any]"\n' .. string.rep('additional detail ', 20)
vim.diagnostic.set(vim.api.nvim_create_namespace('diagnostics-check'), buf, {
  { lnum = 0, col = 40, end_col = 50, message = message, severity = vim.diagnostic.severity.ERROR },
})
vim.fn.maparg('s<Space>', 'n', false, true).callback()
assert(vim.wait(20000, function()
  return vim.bo.filetype == 'ddu-ff' and vim.wo.wrap and vim.wo.linebreak
    and #vim.fn['ddu#ui#get_items']() == 1
end, 50), 'diagnostics UI timed out')
local items = vim.fn['ddu#ui#get_items']()
local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
assert(lines[1] == items[1].word, 'rendered diagnostic was truncated')
assert(vim.api.nvim_win_get_height(0) >= 8, 'wrapped message has insufficient height')
assert(vim.fn.screenpos(0, 1, #lines[1]).row > 0, 'end of diagnostic is not visible')
-- Dispatch real input so pending cursor events are part of the regression test.
vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<CR>', true, false, true), 'mtx', false)
local float_win
assert(vim.wait(5000, function()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_config(win).relative ~= '' then
      local text = table.concat(vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false), '\n')
      if text:find('Type "float32" is not assignable', 1, true) then float_win = win; return true end
    end
  end
  return false
end, 20), 'diagnostic detail float missing')
assert(vim.api.nvim_get_current_buf() == buf, 'jump failed')
assert(vim.deep_equal(vim.api.nvim_win_get_cursor(0), {1, 40}), 'incorrect jump position')
vim.api.nvim_exec_autocmds('CursorMoved', {})
local settled = false
vim.defer_fn(function() settled = true end, 250)
assert(vim.wait(1000, function() return settled end, 20))
assert(vim.api.nvim_win_is_valid(float_win), 'float closed after the jump')
vim.api.nvim_win_set_cursor(0, {2, 0})
vim.api.nvim_exec_autocmds('CursorMoved', {})
assert(not vim.api.nvim_win_is_valid(float_win), 'float should close on subsequent movement')
print('Long diagnostic rendering and persistent Enter float: OK')
