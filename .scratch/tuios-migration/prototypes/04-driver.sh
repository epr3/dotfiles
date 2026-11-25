#!/usr/bin/env bash
# Ticket 04 driver: production per-pane Neovim recovery in TUIOS.
#
# Exercises the production wiring from this repository -- .config/nvim's real
# init.lua and .zshenv's guard -- against an isolated TUIOS daemon. A temporary
# HOME holds a copy of the Neovim config and of the existing plugin/Mason
# installs, so no bootstrap, home link, user session or real Neovim state is
# touched.
#
#   ./04-driver.sh            # run every check, print PASS/FAIL summary
#
# Environment overrides:
#   TUIOS04_BASE       work dir (default: opencode temp /tuios04-run)
#   TUIOS04_RT         XDG_RUNTIME_DIR (default /tmp/tuios04rt; keep it short
#                      for the macOS unix-socket path limit)
#   TUIOS04_REAL_HOME  home whose Neovim data dir seeds the temp HOME
#   TUIOS04_REAL_DATA  Neovim data dir (default <real home>/.local/share)
set -u

TUIOS=${TUIOS04_TUIOS:-/opt/homebrew/bin/tuios}
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
BASE=${TUIOS04_BASE:-/private/var/folders/9m/gz359d257bzc6w13j1frt4q80000gn/T/opencode/tuios04-run}
RT=${TUIOS04_RT:-/tmp/tuios04rt}
REAL_HOME=${TUIOS04_REAL_HOME:-$HOME}
REAL_DATA=${TUIOS04_REAL_DATA:-${XDG_DATA_HOME:-$REAL_HOME/.local/share}}

export HOME="$BASE/home"
export XDG_RUNTIME_DIR="$RT"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_CONFIG_HOME="$BASE/config"
export XDG_DATA_HOME="$HOME/.local/share"
export SHELL=/bin/zsh
unset TUIOS_ENV TUIOS_PANE_ID TUIOS_WINDOW_ID TUIOS_RESTORED TUIOS_SESSION
unset TUIOS_SERVER TUIOS_SOCKET ZELLIJ ZELLIJ_PANE_ID ZELLIJ_SESSION_NAME

SESSION=recover
WORK=$BASE/work
SESSDIR=$XDG_STATE_HOME/nvim/tuios-sessions
FAILURES=0

cleanup() {
  "$TUIOS" kill-server >/dev/null 2>&1 || true
}
trap cleanup EXIT

check() { # check <description> <0|1 result>
  if [ "$2" -eq 0 ]; then
    printf 'PASS  %s\n' "$1"
  else
    printf 'FAIL  %s\n' "$1"
    FAILURES=$((FAILURES + 1))
  fi
}
assert_eq() { [ "$2" = "$3" ]; check "$1 ($2 == $3)" $?; }
assert_ne() { [ "$2" != "$3" ]; check "$1 ($2 != $3)" $?; }
assert_file() { [ -s "$2" ]; check "$1 ($2)" $?; }
assert_exists() { [ -e "$2" ]; check "$1 ($2)" $?; }
assert_no_file() { [ ! -e "$2" ]; check "$1 ($2 absent)" $?; }
assert_grep() { grep -Fq -- "$2" "$3" 2>/dev/null; check "$1" $?; }
assert_regex() { grep -Eq -- "$2" "$3" 2>/dev/null; check "$1" $?; }

tuios() { "$TUIOS" "$@"; }
send() { # send <window-id> <text>
  "$TUIOS" send-text -s "$SESSION" -w "$1" "$2" >/dev/null
  "$TUIOS" send-keys -s "$SESSION" -w "$1" Enter >/dev/null
}
wait_until() { # wait_until <tries> <command...>
  local tries=$1 i=0
  shift
  while [ "$i" -lt "$tries" ]; do
    if "$@"; then return 0; fi
    i=$((i + 1))
    sleep 0.2
  done
  return 1
}
windows() { "$TUIOS" list-windows -s "$SESSION" --json 2>/dev/null; }
window_field() { windows | jq -r --arg id "$1" --arg f "$2" '.windows[] | select(.window_id == $id) | .[$f]'; }
window_by_cwd() { windows | jq -r --arg cwd "$1" '.windows[] | select(.cwd == $cwd) | .window_id'; }
have_window() { test -n "$(window_by_cwd "$1")"; }
pane_comm() { # pane_comm <window-id>
  local pid
  pid=$(window_field "$1" pid)
  ps -p "$pid" -o comm= 2>/dev/null
}
dump_nvim_state() { # dump_nvim_state <window-id> <output-file>
  send "$1" ":call writefile([getcwd(), expand('%:p'), tabpagenr('\$'), string(winlayout()), string(map(getbufinfo({'buflisted':1}), 'v:val.name'))], '$2')"
  wait_until 40 test -s "$2"
}

echo "=== ticket 04: production TUIOS Neovim recovery (isolated daemon) ==="
"$TUIOS" --version | head -2
nvim --version | head -1
echo

# --- prerequisites ---------------------------------------------------------
if [ ! -d "$REAL_DATA/nvim/site/pack/core/opt" ] || [ ! -d "$REAL_DATA/nvim/mason" ]; then
  echo "BLOCKED: ${REAL_DATA}/nvim/{site/pack/core/opt,mason} missing."
  echo "This driver reuses the machine's installed plugins and Mason packages in"
  echo "the temporary HOME instead of downloading them. Set TUIOS04_REAL_DATA or"
  echo "install Neovim plugins and re-run."
  exit 1
fi

# --- fresh isolated environment -------------------------------------------
echo "--- setup: temp HOME, XDG dirs, isolated daemon ---"
rm -rf "$RT" "$BASE"
mkdir -p "$RT" "$BASE/config" "$HOME/.config" "$HOME/.local/share/nvim/site/pack/core" \
  "$WORK/a" "$WORK/b" "$WORK/c"
chmod 700 "$RT" "$HOME"
ln -s "$REPO/.zshenv" "$HOME/.zshenv"
cp -R "$REPO/.config/nvim" "$HOME/.config/nvim"
cp -R "$REAL_DATA/nvim/site/pack/core/opt" "$HOME/.local/share/nvim/site/pack/core/opt"
cp -R "$REAL_DATA/nvim/mason" "$HOME/.local/share/nvim/mason"
printf 'alpha one\n' >"$WORK/a/alpha.txt"
printf 'alpha two\n' >"$WORK/a/alpha2.txt"
printf 'beta one\n' >"$WORK/b/beta.txt"
printf 'beta two\n' >"$WORK/b/beta2.txt"

echo "HOME=$HOME"
echo "XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR"
echo "XDG_STATE_HOME=$XDG_STATE_HOME"
echo "XDG_CONFIG_HOME=$XDG_CONFIG_HOME"

# Install the one plugin the temp HOME does not already have. Cloning directly
# keeps the setup independent of vim.pack's asynchronous installer (which
# aborts when headless Neovim exits during startup); the temp config/data dirs
# only, so no real Neovim state is written.
git clone --quiet --depth 1 https://github.com/Tim4c/tuios-nvim-navigator.git \
  "$XDG_DATA_HOME/nvim/site/pack/core/opt/tuios-nvim-navigator"
assert_exists "navigator plugin is available in the temp data dir" \
  "$XDG_DATA_HOME/nvim/site/pack/core/opt/tuios-nvim-navigator/lua"

# =========================================================================
echo
echo "--- A. production module: headless registration, cleanup, dispatch ---"
# The module registers on VimEnter; headless -c commands run before it, so fire
# the event explicitly and let the event loop run the deferred save.
HEAD_PANE=11111111-1111-4111-8111-111111111111
HEAD_OUT=$BASE/headless.out
XDG_CONFIG_HOME="$HOME/.config" \
  TUIOS_ENV=1 TUIOS_PANE_ID=$HEAD_PANE TUIOS_SESSION=$SESSION \
  nvim --headless "$WORK/a/alpha.txt" \
  +'lua vim.api.nvim_exec_autocmds("VimEnter", {})' \
  +'lua vim.wait(2000)' \
  +'lua local d=vim.fn.stdpath("state").."/tuios-sessions"; local f=d.."/"..vim.env.TUIOS_PANE_ID..".reg"; print("REG="..vim.fn.filereadable(f)); print("DIRMODE="..vim.fn.getfperm(d)); print("REGMODE="..vim.fn.getfperm(f)); print("SESSMODE="..vim.fn.getfperm(d.."/"..vim.env.TUIOS_PANE_ID..".vim"))' \
  +'qa' >"$HEAD_OUT" 2>&1
assert_grep "headless nvim inside TUIOS wrote a registration" 'REG=1' "$HEAD_OUT"
assert_grep "registration directory is 0700" 'DIRMODE=rwx------' "$HEAD_OUT"
assert_grep "registration file is 0600" 'REGMODE=rw-------' "$HEAD_OUT"
assert_grep "session file is 0600" 'SESSMODE=rw-------' "$HEAD_OUT"
assert_no_file "normal :qa removed the headless registration" "$SESSDIR/$HEAD_PANE.reg"
assert_no_file "normal :qa removed the headless session file" "$SESSDIR/$HEAD_PANE.vim"
case "$SESSDIR" in
  "$REPO"/*) check "session state lives outside the tracked repository" 1 ;;
  *) check "session state lives outside the tracked repository ($SESSDIR)" 0 ;;
esac

# Registration shape: five plain lines (header, pane, session, file, editor).
HEAD_OUT=$BASE/headless-shape.out
XDG_CONFIG_HOME="$HOME/.config" \
  TUIOS_ENV=1 TUIOS_PANE_ID=$HEAD_PANE TUIOS_SESSION=$SESSION \
  nvim --headless "$WORK/a/alpha.txt" \
  +'lua vim.api.nvim_exec_autocmds("VimEnter", {})' \
  +'lua vim.wait(2000)' \
  +'lua local f=vim.fn.stdpath("state").."/tuios-sessions/"..vim.env.TUIOS_PANE_ID..".reg"; for _, line in ipairs(vim.fn.readfile(f)) do print("LINE="..line) end' \
  +'qa' >"$HEAD_OUT" 2>&1
assert_grep "registration header is the versioned plain-text marker" \
  'LINE=tuios-nvim-session 1' "$HEAD_OUT"
assert_grep "registration carries the TUIOS window id" "LINE=$HEAD_PANE" "$HEAD_OUT"
assert_grep "registration carries the TUIOS session name" "LINE=$SESSION" "$HEAD_OUT"

# No TUIOS pane: nothing is written.
XDG_CONFIG_HOME="$HOME/.config" \
  TUIOS_PANE_ID=$HEAD_PANE TUIOS_SESSION=$SESSION \
  nvim --headless "$WORK/a/alpha.txt" +'qa' >/dev/null 2>&1
assert_no_file "outside TUIOS no registration is written" "$SESSDIR/$HEAD_PANE.reg"

# Both environments present: TUIOS wins and the Zellij module is not called.
mkdir -p "$BASE/bin"
cat >"$BASE/bin/zellij" <<'EOF'
#!/bin/sh
echo "called $*" >>"$TUIOS04_ZELLIJ_LOG"
EOF
chmod +x "$BASE/bin/zellij"
TUIOS04_ZELLIJ_LOG=$BASE/zellij-called.log
export TUIOS04_ZELLIJ_LOG
XDG_CONFIG_HOME="$HOME/.config" \
  BOTH_OUT=$BASE/both-env.out
PATH="$BASE/bin:$PATH" ZELLIJ=1 ZELLIJ_PANE_ID=1 \
  TUIOS_ENV=1 TUIOS_PANE_ID=$HEAD_PANE TUIOS_SESSION=$SESSION \
  nvim --headless "$WORK/a/alpha.txt" \
  +'lua vim.api.nvim_exec_autocmds("VimEnter", {})' \
  +'lua vim.wait(2000)' \
  +'lua local d=vim.fn.stdpath("state").."/tuios-sessions"; print("REG="..vim.fn.filereadable(d.."/"..vim.env.TUIOS_PANE_ID..".reg"))' \
  +'qa' >"$BOTH_OUT" 2>&1
unset TUIOS04_ZELLIJ_LOG
assert_grep "both environments: the TUIOS registration is written" 'REG=1' "$BOTH_OUT"
assert_no_file "both environments: Zellij resurrection is never registered" "$BASE/zellij-called.log"
assert_no_file "both environments: no Zellij session state is written" \
  "$XDG_STATE_HOME/nvim/zellij-sessions/1.vim"
rm -f "$SESSDIR/$HEAD_PANE.reg" "$SESSDIR/$HEAD_PANE.vim"

# =========================================================================
echo
echo "--- B. shell guard decisions (fake editor, no daemon needed) ---"
GUARD_PANE=33333333-3333-4333-8333-333333333333
GUARD_FILE=$SESSDIR/$GUARD_PANE.vim
mkdir -p "$SESSDIR"
printf 'guard session\n' >"$GUARD_FILE"
cat >"$BASE/fake-nvim" <<'EOF'
#!/bin/sh
echo "FAKE_NVIM $*"
EOF
chmod +x "$BASE/fake-nvim"
write_reg() { # write_reg <pane> <session> <session-file> <executable>
  printf 'tuios-nvim-session 1\n%s\n%s\n%s\n%s\n' "$1" "$2" "$3" "$4" >"$SESSDIR/$GUARD_PANE.reg"
}
guard() { # guard <session> <restored> ; prints the shell body or the fake editor
  TUIOS_ENV=1 TUIOS_PANE_ID=$GUARD_PANE TUIOS_SESSION="$1" TUIOS_RESTORED="$2" \
    /bin/zsh -c 'echo REACHED_SHELL'
}
write_reg "$GUARD_PANE" "$SESSION" "$GUARD_FILE" "$BASE/fake-nvim"
assert_grep "restored pane with a matching registration reopens the editor" \
  'FAKE_NVIM -S ' <(guard "$SESSION" 1)
assert_grep "not-restored pane stays a shell" 'REACHED_SHELL' <(guard "$SESSION" 0)
write_reg 44444444-4444-4444-8444-444444444444 "$SESSION" "$GUARD_FILE" "$BASE/fake-nvim"
assert_grep "registration for another pane is refused" 'REACHED_SHELL' <(guard "$SESSION" 1)
write_reg "$GUARD_PANE" "$SESSION" "$SESSDIR/missing.vim" "$BASE/fake-nvim"
assert_grep "missing session file is refused" 'REACHED_SHELL' <(guard "$SESSION" 1)
write_reg "$GUARD_PANE" another-session "$GUARD_FILE" "$BASE/fake-nvim"
assert_grep "registration for another session is refused" 'REACHED_SHELL' <(guard "$SESSION" 1)
write_reg "$GUARD_PANE" "$SESSION" "$GUARD_FILE" "$BASE/fake-nvim.missing"
assert_grep "non-executable editor path is refused" 'REACHED_SHELL' <(guard "$SESSION" 1)
printf 'corrupt\n' >"$SESSDIR/$GUARD_PANE.reg"
assert_grep "corrupt registration is refused" 'REACHED_SHELL' <(guard "$SESSION" 1)
write_reg "$GUARD_PANE" another-session "$GUARD_FILE" "$BASE/fake-nvim"
assert_grep "TUIOS_RESTORED is consumed even when recovery is skipped" \
  'restored=[unset]' \
  <(TUIOS_ENV=1 TUIOS_PANE_ID=$GUARD_PANE TUIOS_SESSION="$SESSION" TUIOS_RESTORED=1 \
    /bin/zsh -c 'echo "restored=[${TUIOS_RESTORED:-unset}]"')
assert_grep "outside TUIOS the guard does nothing" \
  'REACHED_SHELL' \
  <(TUIOS_PANE_ID=$GUARD_PANE TUIOS_RESTORED=1 /bin/zsh -c 'echo REACHED_SHELL')
rm -f "$SESSDIR/$GUARD_PANE.reg" "$GUARD_FILE"

# =========================================================================
echo
echo "--- C. isolation and three real panes ---"
tuios new "$SESSION" --detach --cwd "$WORK/a" >/dev/null 2>&1
wait_until 100 have_window "$WORK/a"
A=$(window_by_cwd "$WORK/a")
assert_exists "daemon socket is inside the temp XDG_RUNTIME_DIR" "$RT/tuios/tuios.sock"
DPID=$(cat "$RT/tuios/tuios.sock.pid" 2>/dev/null)
kill -0 "$DPID" 2>/dev/null
check "daemon pid $DPID from the isolated pid file is alive" $?
echo "daemon process: $(ps -p "$DPID" -o command= 2>/dev/null)"
assert_exists "session state is inside the temp XDG_STATE_HOME" "$XDG_STATE_HOME/tuios/sessions"

B=$(tuios new-window -s "$SESSION" --cwd "$WORK/b" --print-id)
C=$(tuios new-window -s "$SESSION" --cwd "$WORK/c" --print-id)
wait_until 100 have_window "$WORK/b"
echo "pane A=$A"
echo "pane B=$B"
echo "pane C=$C"
[ -n "$A" ] && [ -n "$B" ] && [ -n "$C" ]
check "three panes exist in different cwds" $?

send "$A" 'nvim alpha.txt'
send "$B" 'nvim beta.txt'
wait_until 200 test -s "$SESSDIR/$A.reg"
wait_until 200 test -s "$SESSDIR/$B.reg"
assert_file "pane A registered its nvim session" "$SESSDIR/$A.reg"
assert_file "pane B registered its nvim session" "$SESSDIR/$B.reg"
assert_eq "registration pane id equals the TUIOS window id (A)" \
  "$(sed -n 2p "$SESSDIR/$A.reg")" "$A"
assert_eq "registration session name is the TUIOS session (A)" \
  "$(sed -n 3p "$SESSDIR/$A.reg")" "$SESSION"
assert_eq "registration points at the pane's session file (A)" \
  "$(sed -n 4p "$SESSDIR/$A.reg")" "$SESSDIR/$A.vim"
assert_exists "registration executable is Neovim (A)" "$(sed -n 5p "$SESSDIR/$A.reg")"

send "$A" ':vsplit alpha2.txt'
send "$B" ':tabnew beta2.txt'
echo "waiting 17s for the 15s autosave..."
sleep 17
assert_regex "A session file restores a split" '^vsplit' "$SESSDIR/$A.vim"
assert_grep "A session file keeps both buffers" 'alpha2.txt' "$SESSDIR/$A.vim"
assert_grep "A session file keeps the pane cwd" "cd $WORK/a" "$SESSDIR/$A.vim"
assert_regex "B session file restores a second tab" '^tabnew' "$SESSDIR/$B.vim"
assert_grep "B session file keeps both buffers" 'beta2.txt' "$SESSDIR/$B.vim"
assert_grep "B session file keeps the pane cwd" "cd $WORK/b" "$SESSDIR/$B.vim"

PRE_DPID=$DPID
PRE_A_PTY=$(window_field "$A" pty_id)
PRE_B_PTY=$(window_field "$B" pty_id)
PRE_B_PID=$(window_field "$B" pid)
assert_eq "pane C is an ordinary shell before the restart" "$(pane_comm "$C")" /bin/zsh

# =========================================================================
echo
echo "--- D. daemon kill + resurrection: automatic reopen in original panes ---"
tuios kill-server >/dev/null 2>&1
for _ in $(seq 1 10); do
  [ -s "$SESSDIR/$A.reg" ] && [ -s "$SESSDIR/$B.reg" ] && break
  sleep 0.2
done
assert_file "registration survives daemon shutdown (A)" "$SESSDIR/$A.reg"
assert_file "registration survives daemon shutdown (B)" "$SESSDIR/$B.reg"
tuios start-server >/dev/null 2>&1
wait_until 200 have_window "$WORK/a"
sleep 2
POST_A=$(window_by_cwd "$WORK/a")
POST_B=$(window_by_cwd "$WORK/b")
POST_C=$(window_by_cwd "$WORK/c")
assert_eq "pane A keeps its window id across resurrection" "$POST_A" "$A"
assert_eq "pane B keeps its window id across resurrection" "$POST_B" "$B"
assert_eq "pane C keeps its window id across resurrection" "$POST_C" "$C"
assert_ne "pane A pty id changes across resurrection" "$(window_field "$A" pty_id)" "$PRE_A_PTY"
assert_ne "pane B pty id changes across resurrection" "$(window_field "$B" pty_id)" "$PRE_B_PTY"
assert_ne "pane B process is a new process" "$(window_field "$B" pid)" "$PRE_B_PID"
assert_eq "pane A working directory is restored" "$(window_field "$A" cwd)" "$WORK/a"
assert_eq "pane B working directory is restored" "$(window_field "$B" cwd)" "$WORK/b"

sleep 6
case "$(pane_comm "$A")" in *nvim) check "restored pane A reopened Neovim automatically" 0 ;; *) check "restored pane A reopened Neovim automatically ($(pane_comm "$A"))" 1 ;; esac
case "$(pane_comm "$B")" in *nvim) check "restored pane B reopened Neovim automatically" 0 ;; *) check "restored pane B reopened Neovim automatically ($(pane_comm "$B"))" 1 ;; esac
assert_eq "restored pane C stayed an ordinary shell" "$(pane_comm "$C")" /bin/zsh

dump_nvim_state "$A" "$BASE/state-A.txt"
dump_nvim_state "$B" "$BASE/state-B.txt"
echo "A state: $(tr '\n' '|' <"$BASE/state-A.txt" 2>/dev/null)"
echo "B state: $(tr '\n' '|' <"$BASE/state-B.txt" 2>/dev/null)"
assert_grep "A reopened the saved buffer set" 'alpha2.txt' "$BASE/state-A.txt"
assert_regex "A reopened with the saved split layout" 'row' "$BASE/state-A.txt"
assert_grep "A reopened in the saved cwd" "$WORK/a" "$BASE/state-A.txt"
assert_grep "B reopened the saved buffer set" 'beta2.txt' "$BASE/state-B.txt"
assert_regex "B reopened with two tabs" '^2$' "$BASE/state-B.txt"
assert_grep "B reopened in the saved cwd" "$WORK/b" "$BASE/state-B.txt"

# =========================================================================
echo
echo "--- E. ordinary shells never launch Neovim ---"
# A valid, matching registration planted in the plain pane C must not fire
# because an ordinary (nested) shell carries no TUIOS_RESTORED signal.
SECOND_PANE=$C
{
  read -r v
  read -r _pane
  read -r s
  read -r f
  read -r n
} <"$SESSDIR/$B.reg"
printf '%s\n%s\n%s\n%s\n%s\n' "$v" "$SECOND_PANE" "$s" "$f" "$n" >"$SESSDIR/$SECOND_PANE.reg"
assert_exists "a matching registration is planted for pane C" "$SESSDIR/$SECOND_PANE.reg"
send "$C" 'zsh'
sleep 2
assert_eq "pane C with a matching registration stays a shell (TUIOS_RESTORED unset)" \
  "$(pane_comm "$C")" /bin/zsh

# =========================================================================
echo
echo "--- F. normal exit clears the registration ---"
send "$A" ':qa'
wait_until 60 test ! -e "$SESSDIR/$A.reg"
assert_no_file "normal :qa removed the registration" "$SESSDIR/$A.reg"
assert_no_file "normal :qa removed the session file" "$SESSDIR/$A.vim"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 200 have_window "$WORK/a"
sleep 4
assert_eq "after normal exit, pane A restores to a plain shell" "$(pane_comm "$A")" /bin/zsh
case "$(pane_comm "$B")" in *nvim) check "pane B still recovers after A closed normally" 0 ;; *) check "pane B still recovers after A closed normally ($(pane_comm "$B"))" 1 ;; esac

# =========================================================================
echo
echo "--- G. stale recovery state ---"
tuios kill-server >/dev/null 2>&1
# The running editor re-registers while the daemon shuts down; corrupt the
# registration only after that has settled, so this tests stale state rather
# than a live editor legitimately asking to be restored.
sleep 2
printf 'not a registration\n' >"$SESSDIR/$SECOND_PANE.reg"
tuios start-server >/dev/null 2>&1
wait_until 200 have_window "$WORK/c"
sleep 4
assert_eq "corrupt registration leaves pane C a shell" "$(pane_comm "$SECOND_PANE")" /bin/zsh
case "$(pane_comm "$B")" in *nvim) check "pane B still recovers after a sibling's corrupt state" 0 ;; *) check "pane B still recovers after a sibling's corrupt state ($(pane_comm "$B"))" 1 ;; esac

# A registration for a window id that no longer exists is never consulted.
DEAD_ID=00000000-0000-4000-8000-000000000000
cp "$SESSDIR/$B.reg" "$SESSDIR/$DEAD_ID.reg"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 200 have_window "$WORK/a"
sleep 4
case "$(pane_comm "$B")" in *nvim) check "stale registration for a vanished pane is harmless" 0 ;; *) check "stale registration for a vanished pane is harmless ($(pane_comm "$B"))" 1 ;; esac
assert_eq "pane A remains a shell after normal exit (second restart)" "$(pane_comm "$A")" /bin/zsh

# =========================================================================
echo
echo "--- H. OpenCode agent recovery asks before resuming ---"
OPTIONS=$BASE/options.json
tuios list-options --json >"$OPTIONS" 2>/dev/null
assert_eq "daemon.resume_agents default is ask" \
  "$(jq -r '.options[] | select(.path == "daemon.resume_agents") | .default' "$OPTIONS")" ask
assert_eq "accepted values are ask, auto, off" \
  "$(jq -r '.options[] | select(.path == "daemon.resume_agents") | (.accepted | join(","))' "$OPTIONS")" ask,auto,off
mkdir -p "$XDG_CONFIG_HOME/tuios"
printf '[daemon]\nresume_agents = "ask"\n' >"$XDG_CONFIG_HOME/tuios/config.toml"
assert_eq "an explicit ask is honoured from config.toml" \
  "$(tuios config origin daemon.resume_agents 2>/dev/null)" 'daemon.resume_agents  config.toml'

# =========================================================================
echo
echo "--- cleanup ---"
tuios kill-server >/dev/null 2>&1 || true
assert_no_file "isolated daemon socket removed" "$RT/tuios/tuios.sock"
echo "isolated daemon stopped; runtime=$RT state=$XDG_STATE_HOME"

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "RESULT: all checks passed"
  exit 0
fi
echo "RESULT: $FAILURES check(s) failed"
exit 1
