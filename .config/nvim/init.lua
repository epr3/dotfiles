-- Leader must be set before plugins load
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

vim.g.have_nerd_font = true

-- [[ Core settings ]]
require 'options'

-- [[ Basic keymaps and autocmds ]]
require 'keymaps'

-- [[ Plugin management via vim.pack ]]
require 'pack'

-- Branch: VS Code Neovim vs standalone Neovim
if vim.g.vscode then
  require 'plugins-vscode'
else
  require 'plugins'
  -- One recovery integration only. TUIOS starts a fresh shell in a restored
  -- pane and never restarts Zellij, so when both environments are present the
  -- TUIOS window identity decides and Zellij resurrection is not registered.
  local tuios_session = require 'nvim.tuios-session'
  if tuios_session.enabled() then
    tuios_session.setup()
  else
    require('nvim.zellij-session').setup()
  end
end

-- vim: ts=2 sts=2 sw=2 et
