-- Prototype init for ticket 02: load only the TUIOS recovery module.
-- Used as 'nvim -u 02-init.lua ...' so the experiment does not depend on, or
-- change, the user's .config/nvim.
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':h')
dofile(root .. '/02-tuios-session.lua').setup { init_path = root .. '/02-init.lua' }

vim.opt.number = true
vim.opt.signcolumn = 'yes'
vim.opt.laststatus = 2
