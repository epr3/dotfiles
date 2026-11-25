#!/usr/bin/env bash
# Ticket 02 driver: prove automatic per-pane Neovim recovery in TUIOS.
#
# Runs entirely against an isolated TUIOS daemon and temporary XDG dirs.
# Never touches the default daemon, the user's Zellij sessions, home links,
# or tracked nvim config.
#
#   ./02-driver.sh            # run every criterion, print PASS/FAIL summary
#
# Environment overrides: TUIOS02_BASE (state/config/work dirs),
# TUIOS02_RT (XDG_RUNTIME_DIR; must stay short for the unix socket path limit).
set -u

TUIOS=${TUIOS02_TUIOS:-/opt/homebrew/bin/tuios}
SERVER=${TUIOS02_SERVER:-nvimproto02}
SESSION=recover
BASE=${TUIOS02_BASE:-/private/var/folders/9m/gz359d257bzc6w13j1frt4q80000gn/T/opencode/tuios02-run}
RT=${TUIOS02_RT:-/tmp/tuios02rt}
PROTO=$(cd "$(dirname "$0")" && pwd)
STATE=$BASE/state
ENVDIR=$BASE/env
WORK=$BASE/work

export XDG_RUNTIME_DIR=$RT XDG_STATE_HOME=$STATE XDG_CONFIG_HOME=$BASE/config
export TUIOS_SERVER=$SERVER
export TUIOS_PROTO_DIR=$PROTO
export TUIOS_PROTO_LOG=$ENVDIR/guard.log
export ZDOTDIR=$BASE/protozdot

FAILURES=0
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
assert_regex() { grep -Eq -- "$2" "$3" 2>/dev/null; check "$1" $?; }
assert_no_file() { [ ! -e "$2" ]; check "$1 ($2 absent)" $?; }
assert_grep() { grep -Fq -- "$2" "$3" 2>/dev/null; check "$1" $?; }
assert_no_grep() { ! grep -Fq -- "$2" "$3" 2>/dev/null; check "$1" $?; }
assert_lacks() { # assert_lacks <description> <haystack> <needle>
  case "$2" in
    *"$3"*) check "$1 (found '$3' in '$2')" 1 ;;
    *) check "$1" 0 ;;
  esac
}

tuios() { "$TUIOS" "$@"; }
send() { # send <window-id> <text>
  tuios send-text -s "$SESSION" -w "$1" "$2" >/dev/null
  tuios send-keys -s "$SESSION" -w "$1" Enter >/dev/null
}
wait_until() { # wait_until <tries> <command...>
  local tries=$1 i
  shift
  i=0
  while [ "$i" -lt "$tries" ]; do
    if "$@"; then return 0; fi
    i=$((i + 1))
    sleep 0.2
  done
  return 1
}
windows() { tuios list-windows -s "$SESSION" --json 2>/dev/null; }
window_by_cwd() {
  windows | jq -r --arg cwd "$1" '.windows[] | select(.cwd == $cwd) | .window_id'
}
window_field() { windows | jq -r --arg id "$1" --arg f "$2" '.windows[] | select(.window_id == $id) | .[$f]'; }
registration() { printf '%s/nvim/tuios-sessions/%s.json' "$STATE" "$1"; }
session_file() { printf '%s/nvim/tuios-sessions/%s.vim' "$STATE" "$1"; }
guard_seen() { grep -Fq -- "guard pane=$1 " "$TUIOS_PROTO_LOG" 2>/dev/null; }
have_window() { test -n "$(window_by_cwd "$1")"; }

dump_nvim_state() { # dump_nvim_state <window-id> <output-file>
  send "$1" ":call writefile([getcwd(), expand('%:p'), tabpagenr('\$'), string(winlayout()), string(map(getbufinfo({'buflisted':1}), 'v:val.name'))], '$2')"
  wait_until 40 test -s "$2"
}

echo "=== ticket 02: per-pane Neovim recovery (isolated TUIOS) ==="
"$TUIOS" --version | head -2
nvim --version | head -1
echo

# --- fresh isolated environment -------------------------------------------
echo "--- setup: isolated daemon and temp XDG dirs ---"
if [ -f "$RT/tuios/servers/$SERVER/tuios.sock.pid" ]; then
  echo "stopping an earlier prototype daemon"
  tuios kill-server >/dev/null 2>&1 || true
fi
rm -rf "$RT" "$STATE" "$ENVDIR" "$WORK" "$BASE/config" "$BASE/protozdot"
mkdir -p "$RT" "$STATE" "$ENVDIR" "$BASE/config" "$BASE/protozdot" \
  "$WORK/a" "$WORK/b" "$WORK/c"
chmod 700 "$RT" "$STATE"
printf 'alpha one\n' >"$WORK/a/alpha.txt"
printf 'alpha two\n' >"$WORK/a/alpha2.txt"
printf 'beta one\n' >"$WORK/b/beta.txt"
printf 'beta two\n' >"$WORK/b/beta2.txt"
# Simulates appending the guard to ~/.zshenv: real env first, then the guard.
cat >"$BASE/protozdot/.zshenv" <<EOF
source "\$HOME/.zshenv"
source "\$TUIOS_PROTO_DIR/02-tuios-recover.zsh"
EOF

echo "XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR"
echo "XDG_STATE_HOME=$XDG_STATE_HOME"
echo "XDG_CONFIG_HOME=$XDG_CONFIG_HOME"
echo "TUIOS_SERVER=$TUIOS_SERVER"

# =========================================================================
echo
echo "--- A. isolation + two real Neovim panes ---"
tuios ls --json >/dev/null 2>&1
[ $? -eq 3 ] || true   # no daemon yet: exit 3 on an empty isolated state
tuios new "$SESSION" --detach --cwd "$WORK/a" >/dev/null 2>&1
tuios new-window -s "$SESSION" --cwd "$WORK/b" >/dev/null
wait_until 60 have_window "$WORK/b"

A=$(window_by_cwd "$WORK/a")
B=$(window_by_cwd "$WORK/b")
echo "pane A=$A"
echo "pane B=$B"
[ -n "$A" ] && [ -n "$B" ]
check "two panes exist in different cwds" $?

SOCK=$RT/tuios/servers/$SERVER/tuios.sock
assert_exists "daemon socket is inside the temp XDG_RUNTIME_DIR" "$SOCK"
DPID=$(cat "$SOCK.pid" 2>/dev/null)
kill -0 "$DPID" 2>/dev/null
check "daemon pid $DPID from the isolated pid file is alive" $?
echo "daemon process: $(ps -p "$DPID" -o command= 2>/dev/null)"
tuios ls --json | jq -e --arg s "$SERVER" 'length > 0 and all(.[]; .server == $s)' >/dev/null 2>&1
check "every listed session reports the isolated server $SERVER" $?
assert_file "named-daemon state is inside the temp XDG_STATE_HOME" \
  "$STATE/tuios-servers/$SERVER/tuios/daemon.log"
echo "socket: $SOCK"
echo "state:  $STATE/tuios-servers/$SERVER"

send "$A" "nvim -u $PROTO/02-init.lua alpha.txt"
send "$B" "nvim -u $PROTO/02-init.lua beta.txt"
wait_until 100 test -s "$(registration "$A")"
wait_until 100 test -s "$(registration "$B")"
sleep 0.5
assert_file "pane A registered its nvim session" "$(registration "$A")"
assert_file "pane B registered its nvim session" "$(registration "$B")"
assert_eq "registration pane id equals TUIOS pane id (A)" \
  "$(jq -r .pane "$(registration "$A")")" "$A"
assert_eq "registration pane id equals TUIOS pane id (B)" \
  "$(jq -r .pane "$(registration "$B")")" "$B"
assert_eq "registration cwd follows the pane cwd (A)" \
  "$(jq -r .cwd "$(registration "$A")")" "$WORK/a"
assert_eq "registration cwd follows the pane cwd (B)" \
  "$(jq -r .cwd "$(registration "$B")")" "$WORK/b"
echo "A registration: $(jq -c '{pane,session,cwd,argv}' "$(registration "$A")")"
echo "B registration: $(jq -c '{pane,session,cwd,argv}' "$(registration "$B")")"

# Give each editor a layout worth restoring: A a vertical split, B a new tab.
send "$A" ':vsplit alpha2.txt'
send "$B" ':tabnew beta2.txt'
echo "waiting 17s for the 15s autosave..."
sleep 17

assert_regex "A session file restores a split" '^vsplit' "$(session_file "$A")"
assert_grep "A session file keeps both buffers" 'alpha2.txt' "$(session_file "$A")"
assert_grep "A session file keeps the pane cwd" "cd $WORK/a" "$(session_file "$A")"
assert_regex "B session file restores a second tab" '^tabnew' "$(session_file "$B")"
assert_grep "B session file keeps both buffers" 'beta2.txt' "$(session_file "$B")"
assert_grep "B session file keeps the pane cwd" "cd $WORK/b" "$(session_file "$B")"

windows | jq -c '.windows[] | {id:.window_id, pty:.pty_id, tty, cwd}' \
  | tee "$ENVDIR/pre-restart-windows.txt"
PRE_A_PTY=$(window_field "$A" pty_id)
PRE_B_PTY=$(window_field "$B" pty_id)
PRE_A_PID=$(window_field "$A" pid)

# =========================================================================
echo
echo "--- B. daemon kill + resurrection: identity, cwd, automatic reopen ---"
tuios kill-server >/dev/null 2>&1
# nvim's exit work may finish just after kill-server returns: allow a moment.
for _ in 1 2 3 4 5 6 7 8 9 10; do
  [ -s "$(registration "$A")" ] && [ -s "$(registration "$B")" ] && break
  sleep 0.2
done
if [ ! -s "$(registration "$A")" ] || [ ! -s "$(registration "$B")" ]; then
  echo "DIAGNOSTIC: registration missing right after kill"
  ls -la "$STATE/nvim/tuios-sessions/" 2>&1 || true
  tail -12 "$TUIOS_PROTO_LOG" 2>/dev/null || true
fi
assert_file "registration survives daemon shutdown (A)" "$(registration "$A")"
assert_file "registration survives daemon shutdown (B)" "$(registration "$B")"

tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/a"
sleep 2
POST_A=$(window_by_cwd "$WORK/a")
POST_B=$(window_by_cwd "$WORK/b")
assert_eq "pane A keeps its window id across resurrection" "$POST_A" "$A"
assert_eq "pane B keeps its window id across resurrection" "$POST_B" "$B"
POST_A_PTY=$(window_field "$A" pty_id)
POST_B_PTY=$(window_field "$B" pty_id)
assert_ne "pane A pty id changes across resurrection (identity is not the PTY)" \
  "$POST_A_PTY" "$PRE_A_PTY"
assert_ne "pane B pty id changes across resurrection (identity is not the PTY)" \
  "$POST_B_PTY" "$PRE_B_PTY"
assert_ne "pane A process is a new shell process" "$(window_field "$A" pid)" "$PRE_A_PID"
assert_eq "pane A working directory is restored" "$(window_field "$A" cwd)" "$WORK/a"
assert_eq "pane B working directory is restored" "$(window_field "$B" cwd)" "$WORK/b"

wait_until 100 guard_seen "$A"
A_EXEC=$(grep -Fc -- "guard pane=$A restored=1 action=exec" "$TUIOS_PROTO_LOG")
assert_eq "restored pane A guard chose exec" "$A_EXEC" 1
wait_until 100 guard_seen "$B"
B_EXEC=$(grep -Fc -- "guard pane=$B restored=1 action=exec" "$TUIOS_PROTO_LOG")
assert_eq "restored pane B guard chose exec" "$B_EXEC" 1

# Let nvim finish restoring the session before asking it for its state.
sleep 3
dump_nvim_state "$A" "$ENVDIR/state-A-after-restore.txt"
dump_nvim_state "$B" "$ENVDIR/state-B-after-restore.txt"
echo "A state: $(tr '\n' '|' <"$ENVDIR/state-A-after-restore.txt" 2>/dev/null)"
echo "B state: $(tr '\n' '|' <"$ENVDIR/state-B-after-restore.txt" 2>/dev/null)"
assert_grep "A reopened the saved buffer set" 'alpha2.txt' "$ENVDIR/state-A-after-restore.txt"
assert_grep "A reopened with the saved split layout" 'row' "$ENVDIR/state-A-after-restore.txt"
assert_grep "A reopened in the saved cwd" "$WORK/a" "$ENVDIR/state-A-after-restore.txt"
assert_grep "B reopened the saved buffer set" 'beta2.txt' "$ENVDIR/state-B-after-restore.txt"
assert_regex "B reopened with two tabs" '^2$' "$ENVDIR/state-B-after-restore.txt"
assert_grep "B reopened in the saved cwd" "$WORK/b" "$ENVDIR/state-B-after-restore.txt"

# =========================================================================
echo
echo "--- C. guards: ordinary shells never launch nvim ---"
assert_grep "a fresh shell logged skip-not-restored" \
  "guard pane=$A restored= action=skip-not-restored" "$TUIOS_PROTO_LOG"

C=$(tuios new-window -s "$SESSION" --cwd "$WORK/c" --print-id 2>/dev/null | tail -1)
[ -n "$C" ]
check "a third, fresh pane exists ($C)" $?
wait_until 40 guard_seen "$C"
assert_lacks "fresh pane C does not run nvim" "$(window_field "$C" title)" nvim

# Fabricate valid recovery state for C, then start an ordinary nested shell.
# TUIOS_RESTORED is unset, so this must stay a shell even though the recovery
# file matches this pane exactly.
jq --arg pane "$C" '.pane = $pane' "$(registration "$B")" >"$(registration "$C")"
assert_eq "fabricated registration matches pane C" \
  "$(jq -r .pane "$(registration "$C")")" "$C"
send "$C" 'zsh'
sleep 2
assert_lacks "non-restored pane with a matching registration does not launch nvim" \
  "$(window_field "$C" title)" nvim
assert_grep "non-restored pane logged skip-not-restored" \
  "guard pane=$C restored= action=skip-not-restored" "$TUIOS_PROTO_LOG"

# =========================================================================
echo
echo "--- D. normal Neovim exit clears the registration ---"
send "$A" ':qa'
wait_until 60 test ! -e "$(registration "$A")"
assert_no_file "normal :qa removed the registration" "$(registration "$A")"
assert_no_file "normal :qa removed the session file" "$(session_file "$A")"
assert_grep "normal exit was reported as a user quit" \
  "nvim-leave pane=$A " "$TUIOS_PROTO_LOG"
assert_grep "normal exit ran the quit branch" "quit=true" "$TUIOS_PROTO_LOG"

# =========================================================================
echo
echo "--- E. stale recovery state is handled safely ---"
# e1: corrupt registration for a pane that will be restored.
printf 'not json at all\n' >"$(registration "$C")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/c"
sleep 3
assert_grep "corrupt registration: restored pane C stays a shell" \
  "guard pane=$C restored=1 action=skip-corrupt" "$TUIOS_PROTO_LOG"
assert_lacks "corrupt registration launched no nvim" "$(window_field "$C" title)" nvim
assert_grep "pane B still recovers after a sibling pane's corrupt state" \
  "guard pane=$B restored=1 action=exec" "$TUIOS_PROTO_LOG"
assert_lacks "pane A stays a shell: its editor was closed normally" \
  "$(window_field "$A" title)" nvim

# e2: well-formed registration whose session file is missing.
jq --arg pane "$C" --arg file "$STATE/nvim/tuios-sessions/missing.vim" \
  '.pane = $pane | .session_file = $file' "$(registration "$B")" >"$(registration "$C")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/c"
sleep 3
assert_grep "missing session file: pane C stays a shell" \
  "guard pane=$C restored=1 action=skip-missing-session" "$TUIOS_PROTO_LOG"
assert_lacks "missing session file launched no nvim" "$(window_field "$C" title)" nvim

# e3: registration whose pane field names a different pane (wrong-pane guard).
jq '.pane = .pane' "$(registration "$B")" >"$(registration "$C")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/c"
sleep 3
assert_grep "foreign pane identity: pane C stays a shell" \
  "guard pane=$C restored=1 action=skip-identity-mismatch" "$TUIOS_PROTO_LOG"
assert_lacks "foreign pane identity launched no nvim" "$(window_field "$C" title)" nvim

# e4: session field for a different session.
jq --arg pane "$C" '.pane = $pane | .session = "other-session"' \
  "$(registration "$B")" >"$(registration "$C")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/c"
sleep 3
assert_grep "foreign session: pane C stays a shell" \
  "guard pane=$C restored=1 action=skip-session-mismatch" "$TUIOS_PROTO_LOG"
assert_lacks "foreign session launched no nvim" "$(window_field "$C" title)" nvim

# e5: a recovery file for a pane that no longer exists is never matched.
CLOSED_ID=00000000-0000-4000-8000-000000000000
jq --arg pane "$CLOSED_ID" '.pane = $pane' "$(registration "$B")" \
  >"$(registration "$CLOSED_ID")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
sleep 4
assert_no_grep "stale registration for a nonexistent pane never fires" \
  "guard pane=$CLOSED_ID" "$TUIOS_PROTO_LOG"

echo
echo "--- guard decisions (all) ---"
sort "$TUIOS_PROTO_LOG" | uniq -c | sed 's/^/  /'

echo
echo "--- cleanup ---"
tuios kill-server >/dev/null 2>&1 || true
echo "isolated daemon stopped; runtime=$RT state=$STATE"

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "RESULT: all checks passed"
  exit 0
fi
echo "RESULT: $FAILURES check(s) failed"
exit 1
 "$ENVDIR/state-B-after-restore.txt"
assert_grep "B reopened in the saved cwd" "$WORK/b" "$ENVDIR/state-B-after-restore.txt"

# =========================================================================
echo
echo "--- C. guards: ordinary shells never launch nvim ---"
assert_grep "a fresh shell logged skip-not-restored" \
  "guard pane=$A restored= action=skip-not-restored" "$TUIOS_PROTO_LOG"

C=$(tuios new-window -s "$SESSION" --cwd "$WORK/c" --print-id 2>/dev/null | tail -1)
[ -n "$C" ]
check "a third, fresh pane exists ($C)" $?
wait_until 40 guard_seen "$C"
assert_lacks "fresh pane C does not run nvim" "$(window_field "$C" title)" nvim

# Fabricate valid recovery state for C, then start an ordinary nested shell.
# TUIOS_RESTORED is unset, so this must stay a shell even though the recovery
# file matches this pane exactly.
jq --arg pane "$C" '.pane = $pane' "$(registration "$B")" >"$(registration "$C")"
assert_eq "fabricated registration matches pane C" \
  "$(jq -r .pane "$(registration "$C")")" "$C"
send "$C" 'zsh'
sleep 2
assert_lacks "non-restored pane with a matching registration does not launch nvim" \
  "$(window_field "$C" title)" nvim
assert_grep "non-restored pane logged skip-not-restored" \
  "guard pane=$C restored= action=skip-not-restored" "$TUIOS_PROTO_LOG"

# =========================================================================
echo
echo "--- D. normal Neovim exit clears the registration ---"
send "$A" ':qa'
wait_until 60 test ! -e "$(registration "$A")"
assert_no_file "normal :qa removed the registration" "$(registration "$A")"
assert_no_file "normal :qa removed the session file" "$(session_file "$A")"
assert_grep "normal exit was reported as a user quit" \
  "nvim-leave pane=$A " "$TUIOS_PROTO_LOG"
assert_grep "normal exit ran the quit branch" "quit=true" "$TUIOS_PROTO_LOG"

# =========================================================================
echo
echo "--- E. stale recovery state is handled safely ---"
# e1: corrupt registration for a pane that will be restored.
printf 'not json at all\n' >"$(registration "$C")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/c"
sleep 3
assert_grep "corrupt registration: restored pane C stays a shell" \
  "guard pane=$C restored=1 action=skip-corrupt" "$TUIOS_PROTO_LOG"
assert_lacks "corrupt registration launched no nvim" "$(window_field "$C" title)" nvim
assert_grep "pane B still recovers after a sibling pane's corrupt state" \
  "guard pane=$B restored=1 action=exec" "$TUIOS_PROTO_LOG"
assert_lacks "pane A stays a shell: its editor was closed normally" \
  "$(window_field "$A" title)" nvim

# e2: well-formed registration whose session file is missing.
jq --arg pane "$C" --arg file "$STATE/nvim/tuios-sessions/missing.vim" \
  '.pane = $pane | .session_file = $file' "$(registration "$B")" >"$(registration "$C")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/c"
sleep 3
assert_grep "missing session file: pane C stays a shell" \
  "guard pane=$C restored=1 action=skip-missing-session" "$TUIOS_PROTO_LOG"
assert_lacks "missing session file launched no nvim" "$(window_field "$C" title)" nvim

# e3: registration whose pane field names a different pane (wrong-pane guard).
jq '.pane = .pane' "$(registration "$B")" >"$(registration "$C")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/c"
sleep 3
assert_grep "foreign pane identity: pane C stays a shell" \
  "guard pane=$C restored=1 action=skip-identity-mismatch" "$TUIOS_PROTO_LOG"
assert_lacks "foreign pane identity launched no nvim" "$(window_field "$C" title)" nvim

# e4: session field for a different session.
jq --arg pane "$C" '.pane = $pane | .session = "other-session"' \
  "$(registration "$B")" >"$(registration "$C")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
wait_until 100 have_window "$WORK/c"
sleep 3
assert_grep "foreign session: pane C stays a shell" \
  "guard pane=$C restored=1 action=skip-session-mismatch" "$TUIOS_PROTO_LOG"
assert_lacks "foreign session launched no nvim" "$(window_field "$C" title)" nvim

# e5: a recovery file for a pane that no longer exists is never matched.
CLOSED_ID=00000000-0000-4000-8000-000000000000
jq --arg pane "$CLOSED_ID" '.pane = $pane' "$(registration "$B")" \
  >"$(registration "$CLOSED_ID")"
tuios kill-server >/dev/null 2>&1
tuios start-server >/dev/null 2>&1
sleep 4
assert_no_grep "stale registration for a nonexistent pane never fires" \
  "guard pane=$CLOSED_ID" "$TUIOS_PROTO_LOG"

echo
echo "--- guard decisions (all) ---"
sort "$TUIOS_PROTO_LOG" | uniq -c | sed 's/^/  /'

echo
echo "--- cleanup ---"
tuios kill-server >/dev/null 2>&1 || true
echo "isolated daemon stopped; runtime=$RT state=$STATE"

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "RESULT: all checks passed"
  exit 0
fi
echo "RESULT: $FAILURES check(s) failed"
exit 1
