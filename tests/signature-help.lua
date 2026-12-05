-- Headless regression: exercise the configured triggers and real float lifecycle.
vim.lsp.enable = function() end
dofile('config/nvim/lua/workbench/lsp.lua')
vim.lsp.get_clients = function()
  return {{ server_capabilities = { signatureHelpProvider = { triggerCharacters = { '(', ',' } } } }}
end
vim.api.nvim_get_mode = function() return { mode = 'i' } end
local float_win
local requests = 0
local request_position
vim.lsp.buf.signature_help = function(opts)
  requests = requests + 1
  request_position = vim.api.nvim_win_get_cursor(0)
  opts.focus_id = 'textDocument/signatureHelp'
  local _
  _, float_win = vim.lsp.util.open_floating_preview({'arange(start, stop, step)'}, 'plaintext', opts)
end
local function type_char(char)
  vim.v.char = char
  vim.api.nvim_exec_autocmds('InsertCharPre', {})
  vim.api.nvim_exec_autocmds('CursorMovedI', {})
  local settled = false
  vim.schedule(function() settled = true end)
  assert(vim.wait(1000, function() return settled end, 10))
end
type_char('(')
assert(vim.wait(1000, function() return requests == 1 end, 10))
assert(vim.api.nvim_win_is_valid(float_win))
for _, char in ipairs({'1', '0'}) do
  type_char(char)
  assert(vim.api.nvim_win_is_valid(float_win), 'number closed signature help')
end
type_char(',')
assert(vim.wait(1000, function() return requests == 2 end, 10))
type_char(' ')
assert(vim.api.nvim_win_is_valid(float_win), 'space closed signature help')
assert(requests == 2, 'ordinary input should not request signature help')
vim.api.nvim_exec_autocmds('InsertLeave', {})
assert(vim.wait(1000, function() return not vim.api.nvim_win_is_valid(float_win) end, 10),
  'signature help should close on InsertLeave')
print('Signature help survives numbers/spaces, refreshes on comma, closes on InsertLeave: OK')
vim.api.nvim_buf_set_lines(0, 0, -1, false, {'np.arange(10, 20) + value'})
vim.api.nvim_win_set_cursor(0, {1, 13})
type_char(',')
assert(vim.api.nvim_win_is_valid(float_win))
vim.api.nvim_win_set_cursor(0, {1, 14})
vim.api.nvim_exec_autocmds('CursorMovedI', {})
assert(vim.api.nvim_win_is_valid(float_win), 'movement inside arguments should keep the hint')
local before_move = requests
vim.api.nvim_win_set_cursor(0, {1, 10})
vim.api.nvim_exec_autocmds('CursorMovedI', {})
assert(vim.wait(1000, function() return requests > before_move end, 10), 'cursor movement should refresh signature')
assert(requests == before_move + 1, 'rapid movement should produce one request')
assert(vim.deep_equal(request_position, {1, 10}), 'request should target the previous argument')
-- Ordinary edits must not cause an additional movement request.
local before_edit = requests
vim.api.nvim_buf_set_text(0, 0, 10, 0, 10, {'5'})
vim.api.nvim_win_set_cursor(0, {1, 11})
vim.api.nvim_exec_autocmds('CursorMovedI', {})
local settled = false
vim.defer_fn(function() settled = true end, 150)
assert(vim.wait(1000, function() return settled end, 10))
assert(requests == before_edit, 'typing should retain the existing hint')
vim.api.nvim_buf_set_lines(0, 0, -1, false, {'np.arange(10, 20) + value'})
vim.api.nvim_win_set_cursor(0, {1, 13})
type_char(',')
-- A queued refresh must not reopen the hint after leaving the call.
vim.api.nvim_win_set_cursor(0, {1, 10})
vim.api.nvim_exec_autocmds('CursorMovedI', {})
local before_exit = requests
vim.api.nvim_win_set_cursor(0, {1, 17})
vim.api.nvim_exec_autocmds('CursorMovedI', {})
assert(not vim.api.nvim_win_is_valid(float_win), 'movement past closing parenthesis should close the hint')
settled = false
vim.defer_fn(function() settled = true end, 150)
assert(vim.wait(1000, function() return settled end, 10))
assert(requests == before_exit, 'leaving call should cancel pending refresh')
vim.api.nvim_win_set_cursor(0, {1, 13})
type_char(',')
assert(vim.api.nvim_win_is_valid(float_win))
vim.api.nvim_win_set_cursor(0, {1, 8})
vim.api.nvim_exec_autocmds('CursorMovedI', {})
assert(not vim.api.nvim_win_is_valid(float_win), 'movement before opening parenthesis should close the hint')
print('Signature help stays inside arguments and closes outside: OK')
