#!/usr/bin/env bash
# Print the collision-resistant TUIOS session name for a worktree and branch.
#
#   Usage: 01-session-name.sh <worktree-path> [branch]
#
# Identity is the pair (repository, branch):
#   repository = the absolute, symlink-resolved git common dir. Every worktree of
#                one repository shares it, and two repositories never do.
#   branch     = the branch name as git spells it, byte for byte.
# The readable part ("wt-<repo>-<branch>") is only a label for humans. The 12
# hex characters of SHA-1 over the exact identity bytes carry the uniqueness, so
# two different identities can never collapse into one name, however the labels
# are sanitized or truncated. 12 hex is 48 bits.
#
# The name is restricted to [A-Za-z0-9._-] and always starts with "wt-", so it
# is safe as a shell word, as a session state file name, and as a command
# argument that cannot be mistaken for a flag.
set -euo pipefail

usage() {
  echo "usage: $(basename "$0") <worktree-path> [branch]" >&2
  exit 2
}

dir=${1:-}
branch=${2:-}
[ -n "$dir" ] || usage
[ -d "$dir" ] || { echo "session-name: no such directory: $dir" >&2; exit 2; }

# The common dir is the same for the main worktree (.git) and every linked
# worktree, so a branch keeps its name when the caller is in either.
common=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || {
  echo "session-name: not a git repository: $dir" >&2
  exit 2
}
common=$(cd "$common" && pwd -P)

if [ -z "$branch" ]; then
  branch=$(git -C "$dir" symbolic-ref --quiet --short HEAD) || {
    echo "session-name: detached HEAD in $dir; pass the branch explicitly" >&2
    exit 2
  }
fi

# git hash-object is a sha256-free, always-present digest and hashes stdin as-is.
digest=$(printf '%s\n%s' "$common" "$branch" | git hash-object --stdin | cut -c1-12)

# A normal repository keeps its git dir at <root>/.git; a bare one is the repo.
repo_root=$(dirname "$common")
repo_name=$(basename "$repo_root")

slug() {
  printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9._-' '-' | tr -s '-' | sed -e 's/^-*//' -e 's/-*$//'
}

label=$(slug "$repo_name")-$(slug "$branch")
label=$(printf '%s' "$label" | sed -e 's/^-*//' -e 's/-*$//')
[ -n "$label" ] || label=session
label=$(printf '%s' "$label" | cut -c1-48 | sed -e 's/-*$//')

printf 'wt-%s-%s\n' "$label" "$digest"
