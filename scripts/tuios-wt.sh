#!/usr/bin/env bash
# Create or reuse the TUIOS session for a branch of this repository.
#
#   tuios-wt <branch> [base]
#   tuios-wt --print-name <branch>
#
# This is the user-facing replacement for Worktrunk's `wt switch` plus its
# Zellij post-switch tab layout. It runs from a checkout of the repository
# (the main worktree or any linked worktree) and:
#
#   1. names the session with the collision-resistant repository-and-branch
#      encoding below, never TUIOS's lossy `<repo>-<branch>` default;
#   2. reuses an existing session untouched: no program restarts, no pane
#      rearrangement (a session someone started by hand in the worktree is
#      reused too);
#   3. creates the worktree with `tuios worktree new --repo` when the branch
#      has none, or hosts a session in the existing worktree when its session
#      is gone;
#   4. builds the familiar three-pane layout (OpenCode on top, lazygit and a
#      shell below at the Zellij proportions) only for a session it created;
#   5. switches the caller's client when the command runs inside a TUIOS
#      pane, and otherwise prints how to attach.
#
# Worktrunk's automatic fetch and upstream rebase are deliberately absent:
# TUIOS never fetches (spec amendment, 2026-11-25). Sync manually when wanted.
#
# The layout commands come from the validated prototype in
# .scratch/tuios-migration/prototypes/01-layout.sh. TUIOS_WORKTREE_OPENCODE_CMD
# and TUIOS_WORKTREE_LAZYGIT_CMD let validation swap in inert long-running
# markers; the defaults are the real programs.
set -euo pipefail

usage() {
  cat >&2 <<'EOF'
usage: tuios-wt <branch> [base]
       tuios-wt --print-name <branch>

Create or reuse the TUIOS session for <branch> of the repository containing
the current directory. A new branch starts from <base>, or from HEAD when
<base> is omitted. --print-name prints the collision-resistant session name
and exits.

Environment:
  TUIOS_BIN                      tuios executable (default: tuios)
  TUIOS_WORKTREE_OPENCODE_CMD    top pane command (default: opencode)
  TUIOS_WORKTREE_LAZYGIT_CMD     lower-left pane command (default: lazygit)
EOF
  exit 2
}

die() {
  printf 'tuios-wt: %s\n' "$*" >&2
  exit 1
}

print_name=0
case "${1:-}" in
  --print-name|-n) print_name=1; shift ;;
  -h|--help) usage ;;
esac

branch=${1:-}
base=${2:-}
[ -n "$branch" ] || usage
[ "$#" -le 2 ] || usage

tuios=${TUIOS_BIN:-tuios}
opencode_cmd=${TUIOS_WORKTREE_OPENCODE_CMD:-opencode}
lazygit_cmd=${TUIOS_WORKTREE_LAZYGIT_CMD:-lazygit}

# Validate before touching anything; this also rejects a leading "-".
git check-ref-format --branch "$branch" >/dev/null 2>&1 ||
  die "not a valid branch name: $branch"

# Repository identity is the canonical git common dir: every worktree of one
# repository shares it, and two repositories never do. The repository root is
# its parent (the container for a bare clone at <root>/.git).
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) ||
  die "not inside a git repository; run tuios-wt from a checkout"
common=$(cd "$common" && pwd -P)
repo=$(dirname "$common")
repo_name=$(basename "$repo")

# Identity encoding (from 01-session-name.sh): the readable label is cosmetic;
# the first 12 hex of SHA-1 over "<repo identity>\n<branch>" carries the
# uniqueness, so sanitizing or truncating the label cannot collapse two
# identities. Names stay in [A-Za-z0-9._-] and always start with "wt-".
digest=$(printf '%s\n%s' "$common" "$branch" | git hash-object --stdin | cut -c1-12)

slug() {
  printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9._-' '-' |
    tr -s '-' | sed -e 's/^-*//' -e 's/-*$//'
}

label=$(slug "$repo_name")-$(slug "$branch")
label=$(printf '%s' "$label" | sed -e 's/^-*//' -e 's/-*$//')
[ -n "$label" ] || label=session
label=$(printf '%s' "$label" | cut -c1-48 | sed -e 's/-*$//')
name="wt-$label-$digest"

if [ "$print_name" -eq 1 ]; then
  printf '%s\n' "$name"
  exit 0
fi

# A name line in `tuios ls --json` needs no unescaping because encoded names
# contain no JSON-special characters; grep -F compares the whole name.
session_exists() {
  { "$tuios" ls --json 2>/dev/null || true; } |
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
  { "$tuios" worktree ls --json 2>/dev/null || true; } | awk '
    /"session": "/ { s = $0; sub(/^.*"session": "/, "", s); sub(/".*$/, "", s) }
    /"path": "/ {
      p = $0; sub(/^.*"path": "/, "", p); sub(/".*$/, "", p)
      if (s != "" && p != "") print s "\t" p
    }' |
    while IFS="$(printf '\t')" read -r sess path; do
      [ -n "$path" ] || continue
      raw=$(cd "$path" 2>/dev/null && pwd -P) || continue
      if [ "$raw" = "$want" ]; then
        printf '%s\n' "$sess"
        break
      fi
    done
}

# The Zellij layout's proportions, measured on a fresh 80x24 session:
# OpenCode 50% of the height on top; below it lazygit at 70% of the width and
# the shell on the right. "up" puts OpenCode above the lone shell window;
# "left --ratio 70 -w shell" puts lazygit beside it; --no-focus leaves
# OpenCode focused, like the layout's focus=true.
apply_layout() {
  local session=$1 worktree=$2 windows
  windows=$("$tuios" list-windows -s "$session" --json 2>/dev/null |
    grep -c '"window_id":' || true)
  if [ "$windows" -ne 1 ]; then
    die "session $session has $windows windows; expected a fresh session with one"
  fi
  "$tuios" set-window -s "$session" --name shell
  # shellcheck disable=SC2086 # a command override may be several words
  "$tuios" split-window up --ratio 50 -s "$session" --cwd "$worktree" \
    --name opencode -- $opencode_cmd
  # shellcheck disable=SC2086
  "$tuios" split-window left --ratio 70 -w shell -s "$session" --cwd "$worktree" \
    --name lazygit --no-focus -- $lazygit_cmd
}

show() {
  if [ -n "${TUIOS_ENV:-}" ]; then
    # Inside a pane TUIOS targets this pane's client, so other terminals are
    # not redirected. Outside, a switch would have to guess; print instead.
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
  # command runs in, which for a script is wherever the shell happens to be,
  # and it would make a worktree of that repository.
  if [ -n "$base" ]; then
    "$tuios" worktree new "$branch" --repo "$repo" --base "$base" --detach --name "$name"
  else
    "$tuios" worktree new "$branch" --repo "$repo" --detach --name "$name"
  fi
  path=$(worktree_path "$branch")
  [ -n "$path" ] || die "git has no worktree for '$branch' after creation"
else
  # The worktree outlived its session (a killed session). Host the session in
  # it; TUIOS recognises the directory as a worktree without running git.
  "$tuios" new "$name" --detach --cwd "$path"
fi

apply_layout "$name" "$path"
show
