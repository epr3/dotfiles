#!/usr/bin/env bash
# Create or reuse the TUIOS worktree session for a branch, then show it.
#
#   Usage: 01-worktree-switch.sh <branch> [base] [repo-dir]
#
# This is the TUIOS-native replacement for Worktrunk's `wt switch` plus the
# Zellij [post-switch] hook, and the prototype of what ticket 03 wires up.
#
#   - The session name is the collision-resistant encoding from
#     01-session-name.sh. TUIOS's derived <repo>-<branch> name is never used:
#     it turns every "/" into "-", so feat/x and feat-x collide, and same-named
#     repositories collide too.
#   - An existing session is selected untouched: no program restart, no
#     rearrangement.
#   - Otherwise the worktree is created by `tuios worktree new --detach`
#     (Worktrunk is no longer the owner) and the OpenCode/lazygit/shell layout
#     is built in the new session.
#   - If the worktree exists but its session does not (the session was killed),
#     a new session is hosted in that worktree; TUIOS recognises the directory
#     as a worktree and groups it under the repository.
#   - A session someone started by hand in that worktree is reused as it is.
#   - The caller's client is switched only when the command runs in a pane;
#     outside TUIOS it prints how to attach.
#
# Worktrunk's automatic fetch and upstream rebase are dropped by the user's
# decision (2026-11-25); this script does not fetch.
set -euo pipefail

usage() {
  echo "usage: $(basename "$0") <branch> [base] [repo-dir]" >&2
  exit 2
}

branch=${1:-}
base=${2:-}
repo=${3:-$PWD}
[ -n "$branch" ] || usage
[ -d "$repo" ] || { echo "worktree-switch: no such directory: $repo" >&2; exit 2; }
repo=$(cd "$repo" && pwd -P)

here=$(cd "$(dirname "$0")" && pwd)
tuios=${TUIOS_BIN:-tuios}
name=$("$here/01-session-name.sh" "$repo" "$branch")

# The session names are restricted to [A-Za-z0-9._-], so a name line in
# `ls --json` needs no unescaping and grep -F can compare it exactly.
session_exists() {
  "$tuios" ls --json 2>/dev/null |
    sed -n 's/^[[:space:]]*"name": "\([^"]*\)",*$/\1/p' |
    grep -Fxq -- "$1"
}

# Path of the worktree that has the branch checked out, if git has one.
worktree_path() {
  git -C "$repo" worktree list --porcelain 2>/dev/null | awk -v ref="refs/heads/$1" '
    $1 == "worktree" { path = substr($0, 10) }
    $1 == "branch" && $2 == ref { print path; exit }'
}

# Name of a session TUIOS already hosts in that directory, whatever started it,
# so a hand-made session is reused instead of duplicated.
session_for_worktree() {
  local want raw path sess
  want=$(cd "$1" && pwd -P)
  "$tuios" worktree ls --json 2>/dev/null | awk '
    /"session": "/ { s = $0; sub(/^.*"session": "/, "", s); sub(/".*$/, "", s) }
    /"path": "/ { p = $0; sub(/^.*"path": "/, "", p); sub(/".*$/, "", p); print s "\t" p }' |
    while IFS="$(printf '\t')" read -r sess path; do
      [ -n "$path" ] || continue
      raw=$(cd "$path" 2>/dev/null && pwd -P) || continue
      if [ "$raw" = "$want" ]; then
        printf '%s\n' "$sess"
        break
      fi
    done
}

show() {
  if [ -n "${TUIOS_ENV:-}" ]; then
    "$tuios" switch-session "$name"
  else
    printf 'session %s is ready; attach with: tuios attach %s\n' "$name" "$name"
  fi
}

if session_exists "$name"; then
  show
  exit 0
fi

path=$(worktree_path "$branch")
if [ -n "$path" ]; then
  session=$(session_for_worktree "$path")
  if [ -n "$session" ]; then
    name=$session
    show
    exit 0
  fi
fi

if [ -z "$path" ]; then
  # --repo is not optional: without it `worktree new` uses the directory the
  # command runs in, which for a global keybinding or a script is wherever the
  # shell happens to be, and it would make a worktree of *that* repository.
  if [ -n "$base" ]; then
    "$tuios" worktree new "$branch" --repo "$repo" --base "$base" --detach --name "$name"
  else
    "$tuios" worktree new "$branch" --repo "$repo" --detach --name "$name"
  fi
  path=$(worktree_path "$branch")
  if [ -z "$path" ]; then
    echo "worktree-switch: git has no worktree for '$branch' after creation" >&2
    exit 1
  fi
else
  "$tuios" new "$name" --detach --cwd "$path"
fi

"$here/01-layout.sh" "$name" "$path"
show
