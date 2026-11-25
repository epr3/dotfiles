#!/usr/bin/env bash
# End-to-end checks for ticket 01: TUIOS-native worktree sessions.
#
#   Usage: 01-prove.sh            (TUIOS_BIN, TUIOS_PROTO_BASE, PROVE_REAL_LAZYGIT)
#
# Everything runs against a throwaway daemon: its own XDG_RUNTIME_DIR, state,
# config, data and HOME under one temp dir. No user daemon, socket, session or
# repository is touched. The daemon is stopped at the end, after checking its
# socket is still inside that temp dir.
#
# python3 reads TUIOS's JSON in assertions only; the prototype scripts
# themselves need bash, git and tuios. Pane programs are inert sleep markers so
# the layout can be measured and its pids compared without starting editors.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
namer="$here/01-session-name.sh"
switcher="$here/01-worktree-switch.sh"
tuios=${TUIOS_BIN:-/opt/homebrew/bin/tuios}
base=${TUIOS_PROTO_BASE:-"${TMPDIR:-/tmp}/tuios01-proto"}

rm -rf "$base"
mkdir -p "$base"/{rt,state,config/tuios,data,cache,home,repos,logs}
# TMPDIR ends in a slash on macOS, and the daemon reports cleaned paths.
base=$(cd "$base" && pwd -P)
logs=$base/logs
export XDG_RUNTIME_DIR="$base/rt"
export XDG_STATE_HOME="$base/state"
export XDG_CONFIG_HOME="$base/config"
export XDG_DATA_HOME="$base/data"
export XDG_CACHE_HOME="$base/cache"
export HOME="$base/home"
# A run started from inside a pane inherits that pane's daemon; drop it.
unset TUIOS_SOCKET TUIOS_SERVER TUIOS_SESSION TUIOS_SESSION_REMOTE \
  TUIOS_PANE_ID TUIOS_WINDOW_ID TUIOS_WINDOW_NAME TUIOS_PANE_TOKEN \
  TUIOS_PANE_GRANTS TUIOS_PANE_HOSTED TUIOS_PANE_TTY TUIOS_RESTORED \
  TUIOS_HOST TUIOS_ENV 2>/dev/null

socket=$XDG_RUNTIME_DIR/tuios/tuios.sock
if [ ${#socket} -gt 103 ]; then
  echo "runtime dir too long for a unix socket path: $socket" >&2
  exit 2
fi

# The sibling worktree convention, copied from Worktrunk's worktree-path.
write_sibling_template() {
  cat >"$XDG_CONFIG_HOME/tuios/config.toml" <<'EOF'
[worktree]
path = "{{ repo_path }}/../{{ branch | sanitize }}"
EOF
}
write_sibling_template
"$tuios" config apply >/dev/null 2>&1

export TUIOS_WORKTREE_OPENCODE_CMD='sleep 3000'
export TUIOS_WORKTREE_LAZYGIT_CMD='sleep 3001'

passed=0 failed=0 skipped=0
ok() { passed=$((passed + 1)); printf 'PASS  %s\n' "$*"; }
bad() { failed=$((failed + 1)); printf 'FAIL  %s\n' "$*"; }
skip() { skipped=$((skipped + 1)); printf 'SKIP  %s\n' "$*"; }
section() { printf '\n== %s\n' "$*"; }
eq() { if [ "$2" = "$3" ]; then ok "$1 ($3)"; else bad "$1: want [$2] got [$3]"; fi; }
ne() { if [ "$2" != "$3" ]; then ok "$1 ($3)"; else bad "$1: both are [$2]"; fi; }
contains() { case "$3" in *"$2"*) ok "$1" ;; *) bad "$1: [$3] does not contain [$2]" ;; esac; }
canon() { (cd "$1" 2>/dev/null && pwd -P); }

clients() {
  "$tuios" list-clients --json 2>/dev/null | awk '
    /"client_id": "/ { id = $0; sub(/^.*"client_id": "/, "", id); sub(/".*$/, "", id) }
    /"session": "/ { s = $0; sub(/^.*"session": "/, "", s); sub(/".*$/, "", s); if (s != "") print id "\t" s }'
}

client_of_session() {
  clients | awk -v want="$1" -F '\t' '$2 == want { id = $1 } END { print id }'
}

session_of_client() {
  clients | awk -v want="$1" -F '\t' '$1 == want { print $2 }'
}

attach_client() { # session tag
  local sess=$1 tag=$2 i=0
  script -q /dev/null "$tuios" attach "$sess" < /dev/null >"$logs/attach-$tag.log" 2>&1 &
  echo $! >>"$logs/client-pids"
  while [ $i -lt 50 ]; do
    [ -n "$(client_of_session "$sess")" ] && return 0
    sleep 0.2
    i=$((i + 1))
  done
  bad "client attached to $sess"
  return 1
}

detach_all() {
  local id
  for id in $(clients | cut -f 1); do
    "$tuios" detach-client --client "$id" >/dev/null 2>&1
  done
  sleep 0.4
}

windows() { # session -> name id x y w h pid cwd focused, one line per pane
  "$tuios" list-windows -s "$1" --json 2>/dev/null | python3 -c '
import json, sys
d = json.load(sys.stdin)
for w in d["windows"]:
    print("\t".join([w["display_name"], w["window_id"], str(w["x"]), str(w["y"]),
                     str(w["width"]), str(w["height"]), str(w["pid"]), w["cwd"],
                     "1" if w["focused"] else "0"]))
'
}

wfield() { # session pane-name column(1-based) -> value
  windows "$1" | awk -v n="$2" -v c="$3" -F '\t' '$1 == n { print $c; exit }'
}

geom() { windows "$1" | cut -f 1-6; }
pidlist() { windows "$1" | cut -f 7 | sort | tr '\n' ' '; }
window_count() { windows "$1" | wc -l | tr -d ' '; }
window_id() { wfield "$1" "$2" 2; }

session_exists_ui() {
  "$tuios" ls --json 2>/dev/null |
    sed -n 's/^[[:space:]]*"name": "\([^"]*\)",*$/\1/p' | grep -Fxq -- "$1"
}

session_row() { # session dotted.field -> value
  "$tuios" ls --json 2>/dev/null | python3 -c '
import json, sys
want, field = sys.argv[1], sys.argv[2]
for s in json.load(sys.stdin):
    if s["name"] == want:
        v = s
        for part in field.split("."):
            v = (v or {}).get(part) if isinstance(v, dict) else None
        print("" if v is None else v)
        break
' "$1" "$2"
}

send_to_shell() { # session output-file command
  local wid i=0
  wid=$(window_id "$1" shell)
  "$tuios" send-text -s "$1" -w "$wid" "$3 >'$2' 2>&1; echo EXIT=\$? >>'$2'
"
  while [ $i -lt 60 ]; do
    grep -q '^EXIT=' "$2" 2>/dev/null && return 0
    sleep 0.2
    i=$((i + 1))
  done
  return 1
}

cleanup() {
  local id p
  for id in $(clients | cut -f 1); do "$tuios" detach-client --client "$id" >/dev/null 2>&1; done
  if [ -f "$logs/client-pids" ]; then
    while read -r p; do kill "$p" 2>/dev/null; done <"$logs/client-pids"
  fi
  # Only a daemon whose socket is inside the temp dir is stopped.
  if [ -S "$socket" ]; then
    case "$socket" in
      "$base"/*) "$tuios" kill-server >/dev/null 2>&1 ;;
      *) echo "refusing to kill daemon at $socket" >&2 ;;
    esac
  fi
}
trap cleanup EXIT

new_repo() {
  mkdir -p "$1"
  git init -q -b main "$1"
  git -C "$1" -c user.email=t@example.com -c user.name=t commit -q --allow-empty -m init
}

# --------------------------------------------------------------------------
section '0. Isolation'
new_repo "$base/repos/proj"
mkdir -p "$base/repos/other"
new_repo "$base/repos/other/proj"
proj=$(canon "$base/repos/proj")
proj2=$(canon "$base/repos/other/proj")

"$tuios" new probe --detach >/dev/null 2>&1
wsock=$("$tuios" whoami --json 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin)["daemon"]["socket"])')
case "$wsock" in
  "$base"/*) ok "daemon socket lives under the temp dir ($wsock)" ;;
  *) bad "daemon socket is outside the temp dir: $wsock" ;;
esac
[ -S "$socket" ] && ok "socket file is at the expected isolated path" || bad "no socket at $socket"
[ -f "$socket.pid" ] && ok "pid file sits beside the isolated socket" || bad "no pid file at $socket.pid"
fresh=$(env -i PATH=/usr/bin:/bin:/opt/homebrew/bin HOME="$base/home" \
  XDG_RUNTIME_DIR="$base/rt-fresh" XDG_STATE_HOME="$base/state-fresh" \
  XDG_CONFIG_HOME="$base/config-fresh" "$tuios" ls --json 2>&1)
eq "an independent environment sees no sessions" '[]' "$fresh"
"$tuios" kill-session probe >/dev/null 2>&1

# --------------------------------------------------------------------------
section '1. Collision-resistant identity'
git -C "$proj" worktree add -q -b feat/retry "$base/repos/feat-retry"
main_name=$("$namer" "$proj" feat/retry)
wt_name=$("$namer" "$base/repos/feat-retry" feat/retry)
eq "same repo and branch from the main checkout and the linked worktree" "$main_name" "$wt_name"

a=$("$namer" "$proj" main)
b=$("$namer" "$proj2" main)
ne "same-named repositories in different paths differ" "$a" "$b"
eq "their readable halves are identical; the digest separates them" "${a%-*}" "${b%-*}"
c=$("$namer" "$proj" feat/x)
d=$("$namer" "$proj" feat-x)
ne "feat/x and feat-x differ" "$c" "$d"
eq "their sanitized labels are identical (the lossy part)" "${c%-*}" "${d%-*}"
e=$("$namer" "$proj" Case)
f=$("$namer" "$proj" case)
ne "case-only branches differ" "$e" "$f"
ne "case-only names stay distinct after case folding" \
  "$(printf '%s' "$e" | tr 'A-Z' 'a-z')" "$(printf '%s' "$f" | tr 'A-Z' 'a-z')"

if printf '%s' "$a" | grep -Eq '^wt-[A-Za-z0-9._-]+-[0-9a-f]{12}$'; then
  ok "names are wt-, a [A-Za-z0-9._-] label, and 12 hex ($a)"
else
  bad "unexpected name shape: $a"
fi
case "$a" in
  */*|*' '*) bad "name is not shell/path safe: $a" ;;
  *) ok "no path separator or space in the name" ;;
esac

new_repo "$base/repos/üñí repo"
g=$("$namer" "$base/repos/üñí repo" feat/x)
case "$g" in
  */*|*' '*) bad "repo path with space/unicode leaks into the name: $g" ;;
  *) ok "a repo directory with a space and non-ASCII characters yields a safe name" ;;
esac

if git check-ref-format --branch -- -dash >/dev/null 2>&1; then
  skip "git accepts a leading-dash branch (unexpected)"
else
  ok "git rejects a leading-dash branch, so that shape cannot reach the hook"
fi
h=$("$namer" "$proj" -dash 2>/dev/null)
case "$h" in
  wt-*) ok "a leading-dash branch string still yields a safe name ($h)" ;;
  '') skip "leading-dash branch name not computed" ;;
  *) bad "unsafe name for a leading-dash branch: $h" ;;
esac
if git check-ref-format --branch 'üñí' >/dev/null 2>&1; then
  i=$("$namer" "$proj" 'üñí')
  case "$i" in
    *' '*|*/*) bad "unicode branch leaks into the name: $i" ;;
    *) ok "a unicode branch name yields a safe ASCII name ($i)" ;;
  esac
else
  skip "git rejects a unicode branch name on this version"
fi

# --------------------------------------------------------------------------
section '2. Create: worktree new + layout (native flow)'
branch=feat/retry
git -C "$proj" worktree remove --force "$base/repos/feat-retry"
git -C "$proj" branch -D feat/retry >/dev/null 2>&1
sess=$("$namer" "$proj" "$branch")

out=$("$switcher" "$branch" main "$proj" 2>&1)
eq "create finishes" 0 "$?"
case "$out" in
  *"attach with: tuios attach"*) ok "outside TUIOS it does not try to switch a client" ;;
  *) bad "unexpected output outside TUIOS: $out" ;;
esac
worktree=$(canon "$base/repos/feat-retry")
[ -d "$worktree" ] && ok "worktree landed at the sibling path from [worktree] path ($worktree)" ||
  bad "worktree is not at $base/repos/feat-retry: $(ls "$base/repos")"
eq "worktree has the branch checked out" "$branch" "$(git -C "$worktree" rev-parse --abbrev-ref HEAD)"
eq "branch was created from --base main" "$(git -C "$proj" rev-parse main)" "$(git -C "$worktree" rev-parse HEAD)"

session_exists_ui "$sess" && ok "session exists with the encoded name ($sess)" || bad "no session named $sess"
ne "the derived <repo>-<branch> name is not used" "proj-feat-retry" "$sess"
session_exists_ui proj-feat-retry && bad "a session with the derived name exists" || ok "no session with the derived name exists"

eq "three panes" 3 "$(window_count "$sess")"
eq "opencode geometry" "0 0 80 12" "$(wfield "$sess" opencode 3) $(wfield "$sess" opencode 4) $(wfield "$sess" opencode 5) $(wfield "$sess" opencode 6)"
eq "lazygit geometry (70% wide)" "0 12 56 12" "$(wfield "$sess" lazygit 3) $(wfield "$sess" lazygit 4) $(wfield "$sess" lazygit 5) $(wfield "$sess" lazygit 6)"
eq "shell geometry (bottom right, 30%)" "56 12 24 12" "$(wfield "$sess" shell 3) $(wfield "$sess" shell 4) $(wfield "$sess" shell 5) $(wfield "$sess" shell 6)"
eq "opencode is focused" 1 "$(wfield "$sess" opencode 9)"
eq "every pane starts in the worktree" "$worktree $worktree $worktree" \
  "$(wfield "$sess" opencode 8) $(wfield "$sess" lazygit 8) $(wfield "$sess" shell 8)"
eq "session is grouped under its repository" "$proj" "$(session_row "$sess" worktree.repo_root)"
eq "worktree branch is reported" "$branch" "$(session_row "$sess" worktree.branch)"
eq "worktree is managed by tuios" True "$(session_row "$sess" worktree.managed)"
pid_before=$(wfield "$sess" opencode 7)
kill -0 "$pid_before" 2>/dev/null && ok "the opencode marker is alive (pid $pid_before)" || bad "marker pid $pid_before is gone"

if [ "${PROVE_REAL_LAZYGIT:-0}" = 1 ] && command -v lazygit >/dev/null 2>&1; then
  TUIOS_WORKTREE_LAZYGIT_CMD='lazygit' "$switcher" real/tui main "$proj" >/dev/null 2>&1
  real=$("$namer" "$proj" real/tui)
  ps -o command= -p "$(wfield "$real" lazygit 7)" | grep -q lazygit &&
    ok "a real lazygit TUI starts in a detached pane" || bad "lazygit did not start"
else
  skip "real lazygit pane (set PROVE_REAL_LAZYGIT=1 to run)"
fi

# --------------------------------------------------------------------------
section '3. Reuse: existing session untouched'
attach_client "$sess" one || true
cid=$(client_of_session "$sess")
[ -n "$cid" ] && ok "one client is attached to the new session" || bad "no client on the new session"

geom_before=$(geom "$sess")
pids_before=$(pidlist "$sess")
out=$(TUIOS_ENV=1 "$switcher" "$branch" main "$proj" 2>&1)
eq "reuse finishes" 0 "$?"
eq "the same client still shows the session" "$cid" "$(client_of_session "$sess")"
eq "reuse keeps the panes and geometry" "$geom_before" "$(geom "$sess")"
eq "reuse keeps every pane's pid" "$pids_before" "$(pidlist "$sess")"
eq "reuse keeps three panes" 3 "$(window_count "$sess")"
eq "the marker process survived reuse" "$pid_before" "$(wfield "$sess" opencode 7)"

TUIOS_ENV=1 "$switcher" retire/one main "$proj" >/dev/null 2>&1
other=$("$namer" "$proj" retire/one)
eq "switching to another branch moves the client" "$other" "$(session_of_client "$cid")"
TUIOS_ENV=1 "$switcher" "$branch" main "$proj" >/dev/null 2>&1
eq "switching back does not restart the programs" "$pids_before" "$(pidlist "$sess")"
eq "switching back does not rearrange the panes" "$geom_before" "$(geom "$sess")"

out=$("$tuios" worktree new "$branch" --repo "$proj" --detach 2>&1)
eq "worktree new on an existing worktree fails" 1 "$?"
contains "the failure names the path" "already exists" "$out"
contains "the failure names the remedy" "remove it with remove-worktree" "$out"

out=$("$tuios" worktree new some/other --repo "$proj" --detach --name "$other" 2>&1)
eq "a colliding --name is refused" 1 "$?"
contains "the name collision is explained" "already exists" "$out"
[ -d "$base/repos/some-other" ] && bad "the refused worktree was left on disk" || ok "the refused worktree was not created"

# --------------------------------------------------------------------------
section '4. Derived names collide; --name does not'
new_repo "$base/repos/sib"
sib=$(canon "$base/repos/sib")
# A nested template gives each branch its own path, so only the name can collide.
cat >"$XDG_CONFIG_HOME/tuios/config.toml" <<'EOF'
[worktree]
path = "{{ repo_path }}/../{{ branch }}"
EOF
"$tuios" config apply >/dev/null 2>&1

out=$("$tuios" worktree new feat/x --repo "$sib" --detach 2>&1)
eq "first derived-name worktree succeeds" 0 "$?"
contains "the derived name is sib-feat-x" "sib-feat-x" "$out"
out=$("$tuios" worktree new feat-x --repo "$sib" --detach 2>&1)
eq "second derived-name worktree fails on the session name" 1 "$?"
contains "the collision is the derived name" "session sib-feat-x already exists" "$out"

name_y=$("$namer" "$sib" feat/y)
name_y_dash=$("$namer" "$sib" feat-y)
out1=$("$tuios" worktree new feat/y --repo "$sib" --detach --name "$name_y" 2>&1)
eq "with --name, feat/y succeeds" 0 "$?"
out2=$("$tuios" worktree new feat-y --repo "$sib" --detach --name "$name_y_dash" 2>&1)
eq "with --name, feat-y succeeds" 0 "$?"
ne "the two encoded names differ" "$name_y" "$name_y_dash"
write_sibling_template
"$tuios" config apply >/dev/null 2>&1

# Same branch in two same-named repositories, created natively by the wrapper.
git -C "$proj" branch -q shared/topic main
git -C "$proj2" branch -q shared/topic main
"$switcher" shared/topic "" "$proj" >/dev/null 2>&1
"$switcher" shared/topic "" "$proj2" >/dev/null 2>&1
a_name=$("$namer" "$proj" shared/topic)
b_name=$("$namer" "$proj2" shared/topic)
session_exists_ui "$a_name" && ok "first repo's session exists" || bad "first repo's session missing"
session_exists_ui "$b_name" && ok "second repo's session exists" || bad "second repo's session missing"
ne "the two sessions have distinct names" "$a_name" "$b_name"
eq "first session's panes are in the first worktree" "$(canon "$base/repos/shared-topic")" "$(wfield "$a_name" shell 8)"
eq "second session's panes are in the second worktree" "$(canon "$base/repos/other/shared-topic")" "$(wfield "$b_name" shell 8)"

# A sibling-path collision for feat/z vs feat-z is loud, never a silent reuse.
out=$("$tuios" worktree new feat/z --repo "$sib" --detach 2>&1)
z_session=$(printf '%s' "$out" | sed -n "s/.*Created session '\(.*\)'.*/\1/p")
[ -n "$z_session" ] && "$tuios" kill-session "$z_session" >/dev/null 2>&1
out=$("$tuios" worktree new feat-z --repo "$sib" --detach 2>&1)
eq "a sibling-path collision is refused, not reused" 1 "$?"
contains "the path collision is named" "already exists" "$out"

# --------------------------------------------------------------------------
section '5. New-session detection'
detach_all
attach_client "$sess" two || true
out=$("$tuios" switch-session --create --cwd "$proj" --json detect-one 2>&1)
contains "switch-session --create reports created=true" '"created": true' "$out"
out=$("$tuios" switch-session --create --cwd "$proj" --json detect-one 2>&1)
contains "the same call on an existing session reports created=false" '"created": false' "$out"
contains "and already=true" '"already": true' "$out"

"$tuios" new probe --detach >/dev/null 2>&1
"$tuios" new probe-2 --detach >/dev/null 2>&1
detect_cid=$(client_of_session detect-one)
out=$("$tuios" switch-session --client "$detect_cid" probe 2>&1)
eq "an exact name wins over a longer prefix" "probe" "$(session_of_client "$detect_cid")"
"$tuios" kill-session probe >/dev/null 2>&1
"$tuios" kill-session probe-2 >/dev/null 2>&1

# --------------------------------------------------------------------------
section '6. Worktree recognition and hand-started sessions'
detach_all
"$tuios" worktree ls --json 2>/dev/null | python3 -c '
import json, sys
want = sys.argv[1]
for row in json.load(sys.stdin):
    if row["session"] == want:
        print(row["managed"], row["branch"])
        break
' "$sess" >"$logs/worktree-row.txt"
eq "worktree ls lists the session as managed" "True $branch" "$(cat "$logs/worktree-row.txt")"

hand=$worktree
"$tuios" kill-session "$sess" >/dev/null 2>&1
attach_client "$b_name" three || true
three_cid=$(client_of_session "$b_name")
"$tuios" new handmade --detach --cwd "$hand" >/dev/null 2>&1
eq "a hand-started session in the worktree is recognised" "$hand" "$(canon "$(session_row handmade worktree.path)")"
TUIOS_ENV=1 "$switcher" "$branch" main "$proj" >/dev/null 2>&1
eq "reuse selects the hand-started session" "handmade" "$(session_of_client "$three_cid")"
if session_exists_ui "$sess"; then
  bad "a duplicate session was created next to the hand-started one"
else
  ok "no duplicate session was created"
fi
"$tuios" kill-session handmade >/dev/null 2>&1

# A worktree that outlived its session is rebuilt in place.
detach_all
attach_client "$b_name" ten || true
TUIOS_ENV=1 "$switcher" "$branch" main "$proj" >/dev/null 2>&1
eq "rebuild after a killed session finishes" 0 "$?"
session_exists_ui "$sess" && ok "the session is back with its encoded name" || bad "no session after rebuild"
eq "rebuild uses the existing worktree" "$worktree" "$(wfield "$sess" shell 8)"
eq "rebuild restores the three-pane layout" 3 "$(window_count "$sess")"

# --------------------------------------------------------------------------
section '7. Client targeting'
detach_all
eq "no attached client" "" "$(clients | cut -f 1 | tr '\n' ' ' | tr -d ' ')"
out=$("$tuios" switch-session "$sess" 2>&1)
eq "switching with no client fails" 1 "$?"
contains "the failure is actionable" "no client is attached to switch" "$out"

attach_client "$sess" four || true
one_cid=$(client_of_session "$sess")
out=$(TUIOS_ENV=1 "$switcher" "$branch" main "$proj" 2>&1)
eq "one attached client is switched without --client" 0 "$?"
eq "the only client shows the session" "$sess" "$(session_of_client "$one_cid")"

# Two clients on different sessions: an unnamed switch from outside a pane is
# refused instead of guessed.
detach_all
attach_client "$sess" five || true
attach_client "$b_name" six || true
out=$(TUIOS_ENV=1 "$switcher" retire/two main "$proj" 2>&1)
eq "two clients, nothing to choose by: the switch fails" 1 "$?"
contains "the ambiguity is explained" "several clients are attached" "$out"
contains "the remedy is explained" "the one to switch must be named" "$out"

cid_a=$(client_of_session "$sess")
out=$("$tuios" switch-session --client "$cid_a" "$b_name" 2>&1)
eq "an explicit --client switch succeeds" 0 "$?"
eq "the named client moved" "$b_name" "$(session_of_client "$cid_a")"
out=$("$tuios" switch-session --client client-000 "$sess" 2>&1)
contains "an unknown client id is refused with the available ids" "no attached client has id" "$out"

# From inside a pane, the client that shows the pane's session is the one that
# moves; a client on another session is untouched.
detach_all
attach_client "$sess" seven || true
attach_client "$b_name" eight || true
cid_a=$(client_of_session "$sess")
cid_b=$(client_of_session "$b_name")
sleep 0.5
send_to_shell "$sess" "$logs/from-pane.out" \
  "TUIOS_ENV=1 '$switcher' forbid/one main '$proj'" ||
  bad "the in-pane wrapper did not finish"
contains "the in-pane run succeeds" "EXIT=0" "$(cat "$logs/from-pane.out" 2>/dev/null)"
forbid=$("$namer" "$proj" forbid/one)
eq "the pane's client moved to the new session" "$forbid" "$(session_of_client "$cid_a")"
eq "the other client stayed where it was" "$b_name" "$(session_of_client "$cid_b")"

# Two clients on the pane's own session: one moves (TUIOS picks the most recent
# input, else the newest attach: internal/session/daemon_command.go
# findTUIClient), and no client on another session is touched.
attach_client "$sess" nine || true
cid_nine=$(client_of_session "$sess")
count_before=$(clients | wc -l | tr -d ' ')
send_to_shell "$sess" "$logs/from-pane2.out" \
  "TUIOS_ENV=1 '$switcher' forbid/two main '$proj'" ||
  bad "the multi-client in-pane wrapper did not finish"
contains "the multi-client in-pane run succeeds" "EXIT=0" "$(cat "$logs/from-pane2.out" 2>/dev/null)"
eq "no client appeared or vanished" "$count_before" "$(clients | wc -l | tr -d ' ')"
eq "the client of the other session was not moved" "$b_name" "$(session_of_client "$cid_b")"
clients >"$logs/clients-final.txt"
forbid_two=$("$namer" "$proj" forbid/two)
eq "exactly one client shows the new session" 1 "$(clients | awk -F '\t' -v s="$forbid_two" '$2 == s' | wc -l | tr -d ' ')"
eq "the client that showed the pane's session moved" "$forbid_two" "$(session_of_client "$cid_nine")"
skip "which same-session client moves is TUIOS's last-input heuristic, not a refusal (observed, source-cited)"

# --------------------------------------------------------------------------
printf '\n== Summary\n'
printf 'passed %d, failed %d, skipped %d\n' "$passed" "$failed" "$skipped"
printf 'logs: %s\n' "$logs"
[ "$failed" -eq 0 ]
