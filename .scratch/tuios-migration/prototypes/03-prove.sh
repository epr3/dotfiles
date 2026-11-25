#!/usr/bin/env bash
# End-to-end checks for ticket 03: the production tuios-wt wrapper and the
# production TUIOS config fragment, exercised against an isolated daemon.
#
#   Usage: 03-prove.sh            (TUIOS_BIN, TUIOS_PROTO_BASE)
#
# Everything runs in a throwaway XDG/HOME tree; no user daemon, session or
# repository is touched. Pane programs are inert sleep markers so the layout
# can be measured and its pids compared without starting editors.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
wrapper="$root/scripts/tuios-wt.sh"
managed="$root/.config/tuios/config.d/10-dotfiles.toml"
tuios=${TUIOS_BIN:-/opt/homebrew/bin/tuios}
base=${TUIOS_PROTO_BASE:-"${TMPDIR:-/tmp}/opencode/tuios03-prove"}

rm -rf "$base"
mkdir -p "$base"/{rt,state,config/tuios/config.d,data,cache,home,repos,logs}
base=$(cd "$base" && pwd -P)
logs=$base/logs
export XDG_RUNTIME_DIR="$base/rt"
export XDG_STATE_HOME="$base/state"
export XDG_CONFIG_HOME="$base/config"
export XDG_DATA_HOME="$base/data"
export XDG_CACHE_HOME="$base/cache"
export HOME="$base/home"
unset TUIOS_SOCKET TUIOS_SERVER TUIOS_SESSION TUIOS_SESSION_REMOTE \
  TUIOS_PANE_ID TUIOS_WINDOW_ID TUIOS_WINDOW_NAME TUIOS_PANE_TOKEN \
  TUIOS_PANE_GRANTS TUIOS_PANE_HOSTED TUIOS_PANE_TTY TUIOS_RESTORED \
  TUIOS_HOST TUIOS_ENV 2>/dev/null

socket=$XDG_RUNTIME_DIR/tuios/tuios.sock
if [ ${#socket} -gt 103 ]; then
  printf 'runtime dir too long for a unix socket path: %s\n' "$socket" >&2
  exit 2
fi

# Reproduce the dotbot link: the managed fragment is linked into a real
# config.d directory beside TUIOS's own config.toml.
[ -x "$wrapper" ] || { printf 'missing production wrapper: %s\n' "$wrapper" >&2; exit 2; }
[ -f "$managed" ] || { printf 'missing production config: %s\n' "$managed" >&2; exit 2; }
ln -s "$managed" "$XDG_CONFIG_HOME/tuios/config.d/10-dotfiles.toml"
before_hash=$(shasum -a 256 "$managed" | awk '{print $1}')

# Markers for the two layout programs.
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

wt() { (cd "$1" && "$wrapper" "${@:2}"); }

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
  printf '%s\n' $! >>"$logs/client-pids"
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

wfield() { # session pane-name column -> value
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

worktree_row() { # session field -> value
  "$tuios" worktree ls --json 2>/dev/null | python3 -c '
import json, sys
want, field = sys.argv[1], sys.argv[2]
for row in json.load(sys.stdin):
    if row["session"] == want:
        print(row[field])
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
  if [ -S "$socket" ]; then
    case "$socket" in
      "$base"/*) "$tuios" kill-server >/dev/null 2>&1 ;;
      *) printf 'refusing to kill daemon at %s\n' "$socket" >&2 ;;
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
section '0. Isolation and the production config'
new_repo "$base/repos/proj"
mkdir -p "$base/repos/other"
new_repo "$base/repos/other/proj"
proj=$(canon "$base/repos/proj")
proj2=$(canon "$base/repos/other/proj")

"$tuios" new boot --detach >/dev/null 2>&1
wsock=$("$tuios" whoami --json 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin)["daemon"]["socket"])')
case "$wsock" in
  "$base"/*) ok "daemon socket lives under the temp dir ($wsock)" ;;
  *) bad "daemon socket is outside the temp dir: $wsock" ;;
esac
[ -S "$socket" ] && ok "socket file is at the expected isolated path" || bad "no socket at $socket"
fresh=$(env -i PATH=/usr/bin:/bin:/opt/homebrew/bin HOME="$base/home" \
  XDG_RUNTIME_DIR="$base/rt-fresh" XDG_STATE_HOME="$base/state-fresh" \
  XDG_CONFIG_HOME="$base/config-fresh" "$tuios" ls --json 2>&1)
eq "an independent environment sees no sessions" '[]' "$fresh"

eq "config.d sets the sibling worktree template" \
  '{{ repo_path }}/../{{ branch | sanitize }}' "$("$tuios" get-config worktree.path)"
eq "config.d enables Neovim navigation hand-back" true "$("$tuios" get-config appearance.nvim_navigation)"
eq "config.d asks before resuming agents" ask "$("$tuios" get-config daemon.resume_agents)"
files_out=$("$tuios" config files)
contains "config files lists the managed fragment" \
  "$XDG_CONFIG_HOME/tuios/config.d/10-dotfiles.toml" "$files_out"
contains "config files lists TUIOS's config.toml" "$XDG_CONFIG_HOME/tuios/config.toml" "$files_out"
eq "the linked fragment points at the dotfiles file" "$managed" \
  "$(readlink "$XDG_CONFIG_HOME/tuios/config.d/10-dotfiles.toml")"
contains "config origin names the managed fragment" "10-dotfiles.toml" \
  "$("$tuios" config origin worktree.path)"
eq "the linked fragment is unchanged after the daemon started" "$before_hash" \
  "$(shasum -a 256 "$managed" | awk '{print $1}')"

# config.toml is TUIOS's file and wins over config.d; a local override belongs
# there. The linked fragment must stay byte-identical.
cp "$XDG_CONFIG_HOME/tuios/config.toml" "$logs/config.toml.bak"
printf '\n[appearance]\nnvim_navigation = false\n' >>"$XDG_CONFIG_HOME/tuios/config.toml"
"$tuios" config apply >/dev/null 2>&1
eq "a config.toml key wins over config.d" false "$("$tuios" get-config appearance.nvim_navigation)"
contains "config origin reports the winning file" "config.toml" \
  "$("$tuios" config origin appearance.nvim_navigation)"
cp "$logs/config.toml.bak" "$XDG_CONFIG_HOME/tuios/config.toml"
"$tuios" config apply >/dev/null 2>&1
eq "restoring config.toml restores the config.d value" true \
  "$("$tuios" get-config appearance.nvim_navigation)"
eq "the linked fragment stayed unchanged through precedence checks" "$before_hash" \
  "$(shasum -a 256 "$managed" | awk '{print $1}')"
"$tuios" kill-session boot >/dev/null 2>&1

# --------------------------------------------------------------------------
section '1. Collision-resistant identity'
name=$(wt "$proj" --print-name feat/retry)
if printf '%s' "$name" | grep -Eq '^wt-[A-Za-z0-9._-]+-[0-9a-f]{12}$'; then
  ok "the name is wt- + a safe label + 12 hex ($name)"
else
  bad "unexpected name shape: $name"
fi
eq "same repo and branch from a linked worktree match the main checkout" "$name" \
  "$(git -C "$proj" worktree add -q -b feat/retry "$base/repos/feat-retry" 2>/dev/null; wt "$base/repos/feat-retry" --print-name feat/retry)"

a=$(wt "$proj" --print-name main)
b=$(wt "$proj2" --print-name main)
ne "same-named repositories in different paths differ" "$a" "$b"
eq "their readable halves are identical; the digest separates them" "${a%-*}" "${b%-*}"
c=$(wt "$proj" --print-name feat/x)
d=$(wt "$proj" --print-name feat-x)
ne "feat/x and feat-x differ" "$c" "$d"
eq "their sanitized labels are identical (the lossy part)" "${c%-*}" "${d%-*}"
e=$(wt "$proj" --print-name Case)
f=$(wt "$proj" --print-name case)
ne "case-only branches differ" "$e" "$f"
ne "case-only names stay distinct after case folding" \
  "$(printf '%s' "$e" | tr 'A-Z' 'a-z')" "$(printf '%s' "$f" | tr 'A-Z' 'a-z')"

git -C "$proj" worktree remove --force "$base/repos/feat-retry"
git -C "$proj" branch -D feat/retry >/dev/null 2>&1

# --------------------------------------------------------------------------
section '2. Create: native worktree, encoded name, familiar layout'
sess=$(wt "$proj" --print-name feat/retry)
out=$(wt "$proj" feat/retry main 2>&1)
eq "create finishes" 0 "$?"
contains "outside TUIOS it prints how to attach" "attach with: tuios attach" "$out"
worktree=$(canon "$base/repos/feat-retry")
[ -d "$worktree" ] && ok "worktree landed at the sibling path from [worktree] path ($worktree)" ||
  bad "worktree is not at $base/repos/feat-retry: $(ls "$base/repos")"
eq "worktree has the branch checked out" "feat/retry" "$(git -C "$worktree" rev-parse --abbrev-ref HEAD)"
eq "branch was created from --base main" "$(git -C "$proj" rev-parse main)" "$(git -C "$worktree" rev-parse HEAD)"
session_exists_ui "$sess" && ok "session exists with the encoded name ($sess)" || bad "no session named $sess"
session_exists_ui proj-feat-retry && bad "a session with the derived name exists" ||
  ok "no session with the lossy derived name exists"

eq "three panes" 3 "$(window_count "$sess")"
eq "opencode geometry (top half)" "0 0 80 12" \
  "$(wfield "$sess" opencode 3) $(wfield "$sess" opencode 4) $(wfield "$sess" opencode 5) $(wfield "$sess" opencode 6)"
eq "lazygit geometry (70% wide)" "0 12 56 12" \
  "$(wfield "$sess" lazygit 3) $(wfield "$sess" lazygit 4) $(wfield "$sess" lazygit 5) $(wfield "$sess" lazygit 6)"
eq "shell geometry (bottom right, 30%)" "56 12 24 12" \
  "$(wfield "$sess" shell 3) $(wfield "$sess" shell 4) $(wfield "$sess" shell 5) $(wfield "$sess" shell 6)"
eq "opencode is focused" 1 "$(wfield "$sess" opencode 9)"
eq "every pane starts in the worktree" "$worktree $worktree $worktree" \
  "$(wfield "$sess" opencode 8) $(wfield "$sess" lazygit 8) $(wfield "$sess" shell 8)"
eq "session is grouped under its repository" "$proj" "$(session_row "$sess" worktree.repo_root)"
eq "worktree branch is reported" feat/retry "$(session_row "$sess" worktree.branch)"
eq "worktree is managed by tuios" True "$(session_row "$sess" worktree.managed)"
pid_before=$(wfield "$sess" opencode 7)
kill -0 "$pid_before" 2>/dev/null && ok "the opencode marker is alive (pid $pid_before)" ||
  bad "marker pid $pid_before is gone"

# --------------------------------------------------------------------------
section '3. Reuse: existing session untouched'
attach_client "$sess" one || true
cid=$(client_of_session "$sess")
[ -n "$cid" ] && ok "one client is attached to the new session" || bad "no client on the new session"
geom_before=$(geom "$sess")
pids_before=$(pidlist "$sess")
out=$(cd "$proj" && TUIOS_ENV=1 "$wrapper" feat/retry 2>&1)
eq "reuse finishes" 0 "$?"
eq "the same client still shows the session" "$cid" "$(client_of_session "$sess")"
eq "reuse keeps the panes and geometry" "$geom_before" "$(geom "$sess")"
eq "reuse keeps every pane's pid" "$pids_before" "$(pidlist "$sess")"
eq "reuse keeps three panes" 3 "$(window_count "$sess")"
eq "the marker process survived reuse" "$pid_before" "$(wfield "$sess" opencode 7)"

# A hand-started session in the worktree is recognised and reused.
detach_all
"$tuios" kill-session "$sess" >/dev/null 2>&1
"$tuios" new handmade --detach --cwd "$worktree" >/dev/null 2>&1
eq "a hand-started session in the worktree is recognised" "$worktree" \
  "$(canon "$(session_row handmade worktree.path)")"
attach_client handmade hand || true
hand_cid=$(client_of_session handmade)
out=$(cd "$proj" && TUIOS_ENV=1 "$wrapper" feat/retry 2>&1)
eq "reuse selects the hand-started session" "handmade" "$(session_of_client "$hand_cid")"
session_exists_ui "$sess" && bad "a duplicate session was created next to the hand-started one" ||
  ok "no duplicate session was created"

# A worktree that outlived its session is rebuilt in place.
detach_all
"$tuios" kill-session handmade >/dev/null 2>&1
out=$(cd "$proj" && "$wrapper" feat/retry 2>&1)
eq "rebuild after a killed session finishes" 0 "$?"
session_exists_ui "$sess" && ok "the session is back with its encoded name" || bad "no session after rebuild"
eq "rebuild uses the existing worktree" "$worktree" "$(wfield "$sess" shell 8)"
eq "rebuild restores the three-pane layout" 3 "$(window_count "$sess")"

# --------------------------------------------------------------------------
section '4. Distinct repositories and collision-prone branches end to end'
git -C "$proj" branch -q shared/topic main
git -C "$proj2" branch -q shared/topic main
wt "$proj" shared/topic >/dev/null 2>&1
wt "$proj2" shared/topic >/dev/null 2>&1
a_name=$(wt "$proj" --print-name shared/topic)
b_name=$(wt "$proj2" --print-name shared/topic)
session_exists_ui "$a_name" && ok "first repo's session exists" || bad "first repo's session missing"
session_exists_ui "$b_name" && ok "second repo's session exists" || bad "second repo's session missing"
ne "the two sessions have distinct names" "$a_name" "$b_name"
eq "first session's panes are in the first worktree" "$(canon "$base/repos/shared-topic")" \
  "$(wfield "$a_name" shell 8)"
eq "second session's panes are in the second worktree" "$(canon "$base/repos/other/shared-topic")" \
  "$(wfield "$b_name" shell 8)"

# feat/x created by the wrapper (its directory is feat-x). feat-x gets a
# worktree made by another route; the wrapper must host a session there with
# its own encoded name rather than colliding on a directory or a derived name.
wt "$proj" feat/x >/dev/null 2>&1
x_name=$(wt "$proj" --print-name feat/x)
x_dash_name=$(wt "$proj" --print-name feat-x)
ne "feat/x and feat-x map to different session names" "$x_name" "$x_dash_name"
git -C "$proj" worktree add -q -b feat-x "$base/repos/feat-x-other" main
wt "$proj" feat-x >/dev/null 2>&1
session_exists_ui "$x_dash_name" && ok "feat-x got its own session beside feat/x" ||
  bad "no session for feat-x"
eq "the feat-x session runs in its separately made worktree" "$(canon "$base/repos/feat-x-other")" \
  "$(wfield "$x_dash_name" shell 8)"

# --------------------------------------------------------------------------
section '5. Client targeting and actionable failures'
detach_all
attach_client "$a_name" two || true
attach_client "$b_name" three || true
cid_a=$(client_of_session "$a_name")
cid_b=$(client_of_session "$b_name")

# From inside a pane, only the caller's client moves.
send_to_shell "$a_name" "$logs/from-pane.out" "$wrapper forbid/one main" ||
  bad "the in-pane wrapper did not finish"
contains "the in-pane run succeeds" "EXIT=0" "$(cat "$logs/from-pane.out" 2>/dev/null)"
forbid=$(wt "$proj" --print-name forbid/one)
eq "the pane's client moved to the new session" "$forbid" "$(session_of_client "$cid_a")"
eq "the other client stayed where it was" "$b_name" "$(session_of_client "$cid_b")"

# Two clients and nothing to choose by: external simulation of a pane-less
# caller with TUIOS_ENV set must fail with TUIOS's actionable refusal.
out=$(cd "$proj" && TUIOS_ENV=1 "$wrapper" forbid/two main 2>&1)
eq "an ambiguous multi-client switch fails" 1 "$?"
contains "the ambiguity is explained" "several clients are attached" "$out"
contains "the remedy is explained" "the one to switch must be named" "$out"

detach_all
out=$(cd "$proj" && TUIOS_ENV=1 "$wrapper" forbid/three main 2>&1)
eq "a switch with no client fails" 1 "$?"
contains "the failure is actionable" "no client is attached to switch" "$out"

out=$(wt "$proj" forbid/four main 2>&1)
eq "outside TUIOS the wrapper does not attempt a switch" 0 "$?"
contains "outside TUIOS it prints attach instructions" "attach with: tuios attach" "$out"

# --------------------------------------------------------------------------
section '6. Worktrunk workflow mapping: list, merge, diff, remove'
detach_all
ship_name=$(wt "$proj" --print-name ship/topic)
wt "$proj" ship/topic main >/dev/null 2>&1
ship_wt=$base/repos/ship-topic
printf 'ship change\n' >"$ship_wt/change.txt"
git -C "$ship_wt" add change.txt
git -C "$ship_wt" -c user.email=t@example.com -c user.name=t commit -q -m 'add change.txt'
eq "worktree ls reports the branch before merge" False "$(worktree_row "$ship_name" merged)"
contains "worktree diff shows the commit" "add change.txt" "$("$tuios" worktree diff "$ship_name" 2>&1)"
doc=$("$tuios" ship merge -s "$ship_name" 2>&1)
eq "ship merge succeeds" 0 "$?"
[ -f "$proj/change.txt" ] && ok "ship merge landed the branch in the main checkout" ||
  bad "main checkout has no change.txt after ship merge"
eq "worktree ls reports MERGED after the merge" True "$(worktree_row "$ship_name" merged)"

# worktree rm removes worktree and session, never the branch.
"$tuios" worktree rm "$ship_name" >/dev/null 2>&1
eq "worktree rm succeeds" 0 "$?"
[ -d "$ship_wt" ] && bad "worktree still exists after worktree rm" || ok "worktree rm removed the worktree"
session_exists_ui "$ship_name" && bad "session still exists after worktree rm" || ok "worktree rm killed the session"
git -C "$proj" show-ref --verify --quiet refs/heads/ship/topic &&
  ok "worktree rm kept the branch" || bad "worktree rm deleted the branch"

# Uncommitted changes are refused, not discarded.
printf 'dirty\n' >"$base/repos/shared-topic/untracked.txt"
out=$("$tuios" worktree rm "$a_name" 2>&1)
eq "worktree rm refuses uncommitted changes" 1 "$?"
contains "the refusal explains the options" "uncommitted" "$out"
[ -d "$base/repos/shared-topic" ] && ok "the refused worktree is still in place" ||
  bad "the refused worktree was removed"

skip "tuios fan keep --merge (needs a live agent harness; mapped, not exercised)"
skip "tuios ship push/pr (sends work off the machine; mapped, not exercised)"

# --------------------------------------------------------------------------
printf '\n== Summary\n'
printf 'passed %d, failed %d, skipped %d\n' "$passed" "$failed" "$skipped"
printf 'logs: %s\n' "$logs"
[ "$failed" -eq 0 ]
