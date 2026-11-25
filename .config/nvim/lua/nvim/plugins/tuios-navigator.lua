-- Alt+arrow moves through Neovim splits first, then TUIOS panes.
-- Requires [appearance] nvim_navigation = true in the TUIOS config; if the
-- keys change on one side, change them on the other. TUIOS uses the same keys
-- in terminal mode, so shells and other programs keep their normal action.
require('tuios-nvim-navigator').setup {}
-- vim: ts=2 sts=2 sw=2 et
