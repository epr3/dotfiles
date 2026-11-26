#!/usr/bin/env bash
# Ticket 05 combined validation: make TUIOS the default and retire Zellij and
# Worktrunk.
#
# Runs the two production end-to-end suites built for tickets 03 and 04, then
# adds a thin pass over the final-state configuration, the Ghostty default and
# repository hygiene. Everything runs against isolated daemons under throwaway
# XDG/HOME trees; no user daemon, session or repository is touched.
#
#   ./05-validate.sh
#
# Exit status is the number of failing checks. Logs stay under the run dir.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
tuios=${TUIOS_BIN:-/opt/homebrew/bin/tuios}
managed="$root/.config/tuios/config.d/10-dotfiles.toml"
base=${TUIOS05_BASE:-"${TMPDIR:-/tmp}/opencode/tuios05-validate"}
rt=${TUIOS05_RT:-/tmp/tuios05rt}
logs="$base/logs"

# The suites manage their own isolation. Capture the real Neovim data dir
# before exporting the throwaway HOME so 04-driver can seed its temp HOME with
# the machine's installed plugins; the inherited XDG dirs are cleared for it.
real_home=${TUIOS04_REAL_HOME:-$HOME}
real_data=${TUIOS04_REAL_DATA:-${XDG_DATA_HOME:-$real_home/.local/share}}

rm -rf "$base" "$rt"
mkdir -p "$base"/{config/tuios/config.d,state,data,cache,home,logs} "$rt"
export XDG_RUNTIME_DIR="$rt"
export XDG_STATE_HOME="$base/state"
export XDG_CONFIG_HOME="$base/config"
export XDG_DATA_HOME="$base/data"
export XDG_CACHE_HOME="$base/cache"
export HOME="$base/home"
unset TUIOS_SOCKET TUIOS_SERVER TUIOS_SESSION TUIOS_PANE_ID TUIOS_WINDOW_ID \
  TUIOS_ENV TUIOS_RESTORED 2>/dev/null

passed=0 failed=0 skipped=0
ok() { passed=$((passed + 1)); printf 'PASS  %s\n' "$*"; }
bad() { failed=$((failed + 1)); printf 'FAIL  %s\n' "$*"; }
skip() { skipped=$((skipped + 1)); printf 'SKIP  %s\n' "$*"; }
section() { printf '\n== %s\n' "$*"; }
eq() { if [ "$2" = "$3" ]; then ok "$1 ($3)"; else bad "$1: want [$2] got [$3]"; fi; }
contains() { case "$3" in *"$2"*) ok "$1" ;; *) bad "$1: [$3] does not contain [$2]" ;; esac; }
not_contains() { case "$3" in *"$2"*) bad "$1: [$3] still contains [$2]" ;; *) ok "$1" ;; esac; }

cleanup() {
  if [ -S "$rt/tuios/tuios.sock" ]; then
    case "$rt" in
      /tmp/tuios05*|"$base"/*) "$tuios" kill-server >/dev/null 2>&1 || true ;;
      *) printf 'refusing to kill a daemon outside the run dir: %s\n' "$rt" >&2 ;;
    esac
  fi
}
trap cleanup EXIT

printf '=== ticket 05: TUIOS default and retirement validation ===\n'
"$tuios" --version | head -2
printf 'run dir: %s\n' "$base"
printf 'runtime: %s\n' "$rt"

# --------------------------------------------------------------------------
section 'A. Ticket 03 suite: worktree sessions end to end'
bash "$here/03-prove.sh" >"$logs/03.log" 2>&1
s03=$?
if [ "$s03" -eq 0 ]; then ok "03-prove.sh passed"; else bad "03-prove.sh failed with status $s03"; fi
printf '%s\n' "$(grep -E '^(passed|FAIL|SKIP)' "$logs/03.log" | tail -8)"

# --------------------------------------------------------------------------
section 'B. Ticket 04 suite: per-pane Neovim recovery end to end'
env -u HOME -u XDG_RUNTIME_DIR -u XDG_STATE_HOME -u XDG_CONFIG_HOME \
  -u XDG_DATA_HOME -u XDG_CACHE_HOME \
  TUIOS04_REAL_HOME="$real_home" TUIOS04_REAL_DATA="$real_data" \
  bash "$here/04-driver.sh" >"$logs/04.log" 2>&1
s04=$?
if [ "$s04" -eq 0 ]; then ok "04-driver.sh passed"; else bad "04-driver.sh failed with status $s04"; fi
printf '%s\n' "$(grep -E '^(RESULT|FAIL)' "$logs/04.log" | tail -5)"

# --------------------------------------------------------------------------
section 'C. Final config: terminal input, theme, keybindings, recovery'
ln -s "$managed" "$XDG_CONFIG_HOME/tuios/config.d/10-dotfiles.toml"
before_hash=$(shasum -a 256 "$managed" | awk '{print $1}')
"$tuios" new boot --detach >/dev/null 2>&1
# The documented activation caveat: a running daemon takes a config write on
# the next apply or restart. The runbook calls it out after changing the
# fragment; this check exercises the successful path.
"$tuios" config apply >/dev/null 2>&1

eq "startup.start_in_terminal_mode" true "$("$tuios" get-config startup.start_in_terminal_mode)"
eq "appearance.theme" catppuccin_macchiato "$("$tuios" get-config appearance.theme)"
eq "appearance.nvim_navigation" true "$("$tuios" get-config appearance.nvim_navigation)"
eq "daemon.resume_agents" ask "$("$tuios" get-config daemon.resume_agents)"
eq "worktree.path" '{{ repo_path }}/../{{ branch | sanitize }}' "$("$tuios" get-config worktree.path)"
themes=$("$tuios" --list-themes 2>&1 || true)
contains "catppuccin_macchiato is a built-in theme" catppuccin_macchiato "$themes"
contains "config origin names the managed fragment for the preset" "10-dotfiles.toml" \
  "$("$tuios" config origin keybindings.preset)"
leader_keys=0
for _ in $(seq 1 50); do
  leader_keys=$("$tuios" keybinds list --json 2>/dev/null | grep -c '"ctrl+g"' || true)
  [ "$leader_keys" -gt 0 ] && break
  sleep 0.2
done
[ "$leader_keys" -gt 0 ] &&
  ok "the Zellij preset is active (ctrl+g leader bindings: $leader_keys)" ||
  bad "no ctrl+g bindings: the Zellij preset is not active"
eq "the linked fragment is unchanged after apply" "$before_hash" \
  "$(shasum -a 256 "$managed" | awk '{print $1}')"
"$tuios" kill-session boot >/dev/null 2>&1

# --------------------------------------------------------------------------
section 'D. Ghostty launches TUIOS and keeps the Alt-arrow keys'
ghostty="$root/.config/ghostty/config"
grep -Fq "command = /bin/zsh -c 'exec /opt/homebrew/bin/tuios'" "$ghostty" &&
  ok "Ghostty command starts TUIOS through zsh (.zshenv exports)" ||
  bad "Ghostty command does not start TUIOS"
not_contains "Ghostty no longer starts Zellij" zellij "$(cat "$ghostty")"
grep -Fq 'keybind = alt+arrow_left=csi:1;3D' "$ghostty" &&
  ok "Alt+Left is delivered as the legacy Alt-arrow sequence" ||
  bad "Alt+Left remap is missing"
grep -Fq 'keybind = alt+arrow_right=csi:1;3C' "$ghostty" &&
  ok "Alt+Right is delivered as the legacy Alt-arrow sequence" ||
  bad "Alt+Right remap is missing"
grep -Fq 'macos-option-as-alt = left' "$ghostty" &&
  ok "macos-option-as-alt stays" || bad "macos-option-as-alt was changed"

# --------------------------------------------------------------------------
section 'E. Repository retirement and package ownership'
[ ! -e "$root/.config/zellij" ] && ok ".config/zellij is gone" || bad ".config/zellij still exists"
[ ! -e "$root/.config/worktrunk" ] && ok ".config/worktrunk is gone" || bad ".config/worktrunk still exists"
[ ! -e "$root/.config/nvim/lua/nvim/zellij-session.lua" ] &&
  ok "the Zellij Neovim module is gone" || bad "the Zellij Neovim module remains"
grep -q '^brew "tuios"' "$root/Brewfile" && ok "the Brewfile owns TUIOS" || bad "TUIOS is not in the Brewfile"
grep -q '^brew "zellij"' "$root/Brewfile" && bad "the Brewfile still lists zellij" || ok "the Brewfile no longer lists zellij"
grep -q '^brew "worktrunk"' "$root/Brewfile" && bad "the Brewfile still lists worktrunk" || ok "the Brewfile no longer lists worktrunk"
not_contains ".zshrc has no Worktrunk shell init" 'wt config shell init' "$(cat "$root/.zshrc")"

leftovers=$(cd "$root" && git grep -n -i -E 'zellij|worktrunk' -- \
  ':!docs/adr/*' ':!.scratch/*' ':!.config/tuios/config.d/10-dotfiles.toml' ':!README.md' 2>/dev/null)
[ -z "$leftovers" ] && ok "no unmanaged Zellij/Worktrunk references remain" ||
  bad "unmanaged references remain: $leftovers"
contains "the config fragment names the Zellij keybinding preset" 'preset = "zellij"' \
  "$(cat "$managed")"
contains "the README describes the TUIOS workflow" '## TUIOS workflow' "$(cat "$root/README.md")"
not_contains "the README no longer mentions Worktrunk" worktrunk "$(cat "$root/README.md")"
contains "the glossary defines session recovery" '**Session recovery**' "$(cat "$root/.config/GLOSSARY.md")"
contains "the ownership doc lists tuios" tuios "$(cat "$root/docs/mise-cli-ownership.md")"
not_contains "the ownership doc no longer lists worktrunk" worktrunk "$(cat "$root/docs/mise-cli-ownership.md")"

# --------------------------------------------------------------------------
section 'F. Syntax and parse checks'
bash -n "$root/scripts/tuios-wt.sh" && ok "bash -n scripts/tuios-wt.sh" || bad "scripts/tuios-wt.sh syntax"
zsh -n "$root/.zshenv" && ok "zsh -n .zshenv" || bad ".zshenv syntax"
zsh -n "$root/.zshrc" && ok "zsh -n .zshrc" || bad ".zshrc syntax"
ruby -ryaml -e 'YAML.load_file(ARGV[0])' "$root/install.conf.yaml" >/dev/null 2>&1 &&
  ok "install.conf.yaml parses as YAML" || bad "install.conf.yaml does not parse"
nvim --headless -u NONE +"lua assert(loadfile('$root/.config/nvim/init.lua'))" +qa >/dev/null 2>&1 &&
  ok "init.lua loads as Lua" || bad "init.lua does not load"
nvim --headless -u NONE +"lua assert(loadfile('$root/.config/nvim/lua/nvim/tuios-session.lua'))" +qa >/dev/null 2>&1 &&
  ok "tuios-session.lua loads as Lua" || bad "tuios-session.lua does not load"

# --------------------------------------------------------------------------
section 'Summary'
printf 'passed %d, failed %d, skipped %d\n' "$passed" "$failed" "$skipped"
printf 'suites: 03=%s 04=%s; logs: %s\n' "$s03" "$s04" "$logs"
[ "$failed" -eq 0 ]
