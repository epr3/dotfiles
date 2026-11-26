# Shared Zsh environment (.zshenv) — sourced for every Zsh invocation,
# including noninteractive shells (scripts, editor-spawned processes).
# Interactive-only setup lives in .zshrc.
# Managed tool resolution: docs/mise-gui-editor-access.md,
# docs/mise-runtime-migration.md.

# Homebrew: executables on PATH for all shells.
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

export XDG_CONFIG_HOME="$HOME/.config"
export AGENT_CONTEXT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/agent/ctx"
export HOMEBREW_PREFIX=/opt/homebrew

# pnpm: prepend once, never duplicating an inherited entry.
export PNPM_HOME="$HOME/Library/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac

# mise shims resolve Managed tools (Node, Python, Ruby, Go) in noninteractive
# Zsh (scripts, editors) without shell activation; interactive Zsh re-resolves
# via mise activate (docs/mise-node-migration.md, docs/mise-runtime-migration.md).
# Prepending keeps mise ahead of pnpm's node.
MISE_SHIMS="$HOME/.local/share/mise/shims"
if [[ -d "$MISE_SHIMS" ]]; then
  case ":$PATH:" in
    *":$MISE_SHIMS:"*) ;;
    *) export PATH="$MISE_SHIMS:$PATH" ;;
  esac
fi

# Pi entry point: `pi` launches the Homebrew-owned Pi-Bolt runtime once
# scripts/pi-entrypoint.sh activate has created $PI_ENTRYPOINT_DIR/pi
# (docs/adr/2026-11-04-homebrew-owned-pi-bolt.md). The default below is
# retyped from scripts/pi-bolt-helpers.sh (the shared definition) because
# .zshenv cannot reliably source repository scripts; keep both expressions
# identical. The dir is prepended only
# while the symlink exists, and only here — after the pnpm and mise blocks —
# so it wins over both: PNPM_HOME (the retained pnpm Pi, the rollback target,
# prepended earlier) and mise shims (prepended last, so a later prepend is
# the only way to precede them). deactivate removes the symlink and nothing
# else, leaving the agent context store and all local state intact; new
# shells then fall back to the previous resolution with no .zshenv change.
PI_ENTRYPOINT_DIR="${PI_ENTRYPOINT_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/pi/bin}"
export PI_ENTRYPOINT_DIR
if [[ -e "$PI_ENTRYPOINT_DIR/pi" ]]; then
  case ":$PATH:" in
    *":$PI_ENTRYPOINT_DIR:"*) ;;
    *) export PATH="$PI_ENTRYPOINT_DIR:$PATH" ;;
  esac
fi

# Append-only PATH helper: adds a directory at the end without duplicating
# an inherited entry.
path_append() {
  case ":$PATH:" in
    *":$1:"*) ;;
    *) PATH="${PATH:+$PATH:}$1" ;;
  esac
}

# Go runtime selection moved to mise, so GOROOT must not pin Homebrew's Go
# (mise's go would pick up the wrong GOROOT). GOPATH keeps its default (~/go).
# `~/go/bin` stays on PATH: existing `go install`-ed tools (gopls, dlv, …)
# keep resolving there.
# Homebrew's bin, then user tool bins — appended with deduplication, in the
# established order and precedence.
path_append "$HOMEBREW_PREFIX/bin"
path_append "$HOME/go/bin"
path_append "$HOME/.poetry/bin"
path_append "$HOME/.local/bin"
path_append "$HOME/.cargo/bin"
path_append "$HOME/.lmstudio/bin"
# OpenCode: prepend the standalone copy so it wins over Homebrew's.
case ":$PATH:" in
  *":$HOME/.opencode/bin:"*) ;;
  *) PATH="$HOME/.opencode/bin:$PATH" ;;
esac
# Make the chosen PATH and Homebrew's zsh visible to child processes.
export PATH SHELL="$HOMEBREW_PREFIX/bin/zsh"
unset -f path_append

# =====================================================================
# TUIOS pane recovery
# =====================================================================

# Reopen the Neovim session saved for this pane after a TUIOS daemon restart.
# TUIOS restores layout and working directories but starts a fresh shell in
# every pane; only a restored pane carries TUIOS_RESTORED=1. The registration
# is written by .config/nvim/lua/nvim/tuios-session.lua (its `register`
# function) as fixed-order plain text, so no JSON reader is needed at every
# shell startup, and it names this exact window id, so an ordinary shell
# never launches an editor and a stale file can never match another pane. Any
# malformed or mismatched state leaves the shell untouched.
function _tuios_restore_nvim() {
  [[ "${TUIOS_ENV:-}" == 1 ]] || return 0
  typeset -r _pane="${TUIOS_PANE_ID:-${TUIOS_WINDOW_ID:-}}"
  [[ -n "$_pane" ]] || return 0

  # One shot: unset TUIOS_RESTORED before anything else so a nested shell in
  # the same pane cannot recover twice.
  typeset -r _restored="${TUIOS_RESTORED:-}"
  unset TUIOS_RESTORED
  [[ "$_restored" == 1 ]] || return 0

  typeset -r _registration="${XDG_STATE_HOME:-$HOME/.local/state}/nvim/tuios-sessions/$_pane.reg"
  [[ -r "$_registration" ]] || return 0

  typeset _version _registered_pane _registered_session _session_file _nvim
  {
    read -r _version &&
      read -r _registered_pane &&
      read -r _registered_session &&
      read -r _session_file &&
      read -r _nvim
  } <"$_registration" || return 0

  [[ "$_version" == 'tuios-nvim-session 1' ]] || return 0
  [[ "$_registered_pane" == "$_pane" ]] || return 0
  [[ -z "${TUIOS_SESSION:-}" || "$_registered_session" == "$TUIOS_SESSION" ]] || return 0
  [[ -s "$_session_file" ]] || return 0
  [[ -x "$_nvim" ]] || return 0

  exec "$_nvim" -S "$_session_file"
}
_tuios_restore_nvim
unset -f _tuios_restore_nvim
