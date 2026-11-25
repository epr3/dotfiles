# Prototype for ticket 02: guarded per-pane Neovim recovery for TUIOS.
# Intended to be sourced from ~/.zshenv, after the normal environment setup.
# Never launches nvim unless TUIOS marks this pane restored AND a registration
# file for this exact pane identity exists and validates.
#
# Prototype-only diagnostics: set TUIOS_PROTO_LOG to append guard decisions.
function _tuios_recover_nvim() {
  [[ "${TUIOS_ENV:-}" == 1 ]] || return 0
  typeset _pane="${TUIOS_PANE_ID:-${TUIOS_WINDOW_ID:-}}"
  [[ -n "$_pane" ]] || return 0

  typeset _state="${XDG_STATE_HOME:-$HOME/.local/state}/nvim/tuios-sessions"
  typeset _reg="$_state/$_pane.json"
  typeset _restored="${TUIOS_RESTORED:-}"
  typeset _action=skip-not-restored
  typeset _file= _reg_pane= _reg_session=

  # One shot: a nested shell in the same pane must not recover again, so the
  # signal never survives this shell's startup.
  unset TUIOS_RESTORED

  if [[ "$_restored" != 1 ]]; then
    _log "$_pane" "$_restored" "$_action"
    return 0
  fi
  if [[ ! -r "$_reg" ]]; then
    _action=skip-no-registration
    _log "$_pane" "$_restored" "$_action"
    return 0
  fi
  if ! command -v jq >/dev/null 2>&1; then
    _action=skip-no-jq
    _log "$_pane" "$_restored" "$_action"
    return 0
  fi

  _reg_pane=$(jq -r '.pane // empty' "$_reg" 2>/dev/null) || _reg_pane=
  _reg_session=$(jq -r '.session // empty' "$_reg" 2>/dev/null) || _reg_session=
  _file=$(jq -r '.session_file // empty' "$_reg" 2>/dev/null) || _file=
  typeset -a _argv
  _argv=("${(@f)$(jq -r '.argv[]? // empty' "$_reg" 2>/dev/null)}")

  if [[ -z "$_reg_pane" || -z "$_file" || ${#_argv} -lt 2 ]]; then
    _action=skip-corrupt
  elif [[ "$_reg_pane" != "$_pane" ]]; then
    _action=skip-identity-mismatch
  elif [[ -n "${TUIOS_SESSION:-}" && "$_reg_session" != "$TUIOS_SESSION" ]]; then
    _action=skip-session-mismatch
  elif [[ ! -s "$_file" ]]; then
    _action=skip-missing-session
  elif [[ ! -x "${_argv[1]}" ]]; then
    _action=skip-no-executable
  else
    _action=exec
  fi
  _log "$_pane" "$_restored" "$_action"
  if [[ "$_action" == exec ]]; then
    export TUIOS_NVIM_RECOVERED=1
    exec "${_argv[@]}"
  fi
  return 0
}

function _log() {
  [[ -n "${TUIOS_PROTO_LOG:-}" ]] || return 0
  print -r -- "guard pane=$1 restored=$2 action=$3" >> "$TUIOS_PROTO_LOG"
}

_tuios_recover_nvim
unset -f _tuios_recover_nvim _log
