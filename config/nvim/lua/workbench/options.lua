local opt = vim.opt

opt.number = true
opt.mouse = "a"
opt.clipboard = "unnamedplus"
opt.breakindent = true
opt.undofile = true
opt.ignorecase = true
opt.smartcase = true
opt.signcolumn = "yes"
opt.updatetime = 250
-- Show completion candidates without inserting or selecting the first match.
opt.completeopt = { "menu", "menuone", "noinsert", "noselect" }
opt.timeoutlen = 400
opt.splitright = true
opt.splitbelow = true
opt.list = true
opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }
opt.inccommand = "split"
opt.cursorline = true
opt.cursorlineopt = "number"
-- Keep signs/folds, then mark the cursor line between its number and the text.
-- Compare absolute lines so cursor movement works without relativenumber.
opt.statuscolumn = '%C%s%=%l %#CursorLineNr#%{v:virtnum == 0 && v:lnum == line(".") ? "▎" : " "} '
opt.scrolloff = 8
opt.termguicolors = true
opt.helplang = { "ja", "en" }
opt.shada = "!,'1000,<50,s10,h,r/tmp/,r/private/"

vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true
vim.opt.autoindent = true
vim.opt.smartindent = true

vim.cmd.colorscheme("habamax")
