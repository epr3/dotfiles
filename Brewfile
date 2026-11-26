tap "dlvhdr/formulae"
tap "meta/fb"
tap "opensec-git/tap"

# rbenv, pyenv, and go were dropped here: mise owns the migrated runtimes
# (docs/mise-runtime-migration.md). Existing local installs are not
# uninstalled; cleanup needs separate human approval.

brew "git"
brew "git-delta"
brew "diffnav"
brew "neovim"
brew "zsh"
# TUIOS is the default terminal multiplexer
# (docs/adr/2026-11-26-tuios-default-multiplexer.md).
brew "tuios"
brew "lazygit"
brew "zoxide"
brew "fzf"
brew "ripgrep"
brew "eza"
brew "oh-my-posh"
brew "btop"
brew "superfile"
brew "bash"
brew "gh"
brew "idb"
brew "rtk"
brew "mise"
# pi-bolt, the compiled Pi runtime, is owned by Homebrew: normal `brew upgrade`
# applies, with no release pin or repo-owned formula
# (docs/adr/2026-11-04-homebrew-owned-pi-bolt.md).
brew "pi-bolt"
# jq verifies the locked mise tool installs in scripts/install-mise-tools.sh,
# which runs before `brew bundle` — so it must be listed here.
brew "jq"

cask "ghostty"
cask "amethyst"
cask "font-inconsolata"
cask "font-inconsolata-nerd-font"
cask "keycastr"
cask "visual-studio-code"
cask "vorssaint"
