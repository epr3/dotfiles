#!/usr/bin/env bash
# Build the familiar worktree layout in a session that has exactly one plain
# shell window: OpenCode on top (half the height), lazygit and a shell below
# (lazygit 70% of the width, the shell the rest), OpenCode focused.
#
#   Usage: 01-layout.sh <session> <worktree-path>
#
# This is the TUIOS equivalent of .config/zellij/layouts/worktree.kdl, measured
# on a detached 80x24 session: opencode 80x12 at y=0, lazygit 56x12 at y=12,
# shell 24x12 at x=56. Only call it for a session that was just created; it
# refuses a session that already has more than one window so a retry cannot
# duplicate panes.
#
# TUIOS_WORKTREE_OPENCODE_CMD / TUIOS_WORKTREE_LAZYGIT_CMD let the checks swap
# in inert long-running markers; the defaults are the real programs.
set -euo pipefail

usage() {
  echo "usage: $(basename "$0") <session> <worktree-path>" >&2
  exit 2
}

session=${1:-}
worktree=${2:-}
[ -n "$session" ] && [ -n "$worktree" ] || usage
[ -d "$worktree" ] || { echo "layout: no such directory: $worktree" >&2; exit 2; }

tuios=${TUIOS_BIN:-tuios}
opencode_cmd=${TUIOS_WORKTREE_OPENCODE_CMD:-opencode}
lazygit_cmd=${TUIOS_WORKTREE_LAZYGIT_CMD:-lazygit}

windows=$("$tuios" list-windows -s "$session" --json | grep -c '"window_id":')
if [ "$windows" -ne 1 ]; then
  echo "layout: session '$session' has $windows windows; expected a freshly created session with one" >&2
  exit 3
fi

# The lone window is focused; name it so the second split can address it after
# the first split moves the focus to OpenCode.
"$tuios" set-window -s "$session" --name shell
# Up puts the new pane above the shell: OpenCode takes the top half.
# shellcheck disable=SC2086 # the command override may be several words
"$tuios" split-window up --ratio 50 -s "$session" --cwd "$worktree" --name opencode -- $opencode_cmd
# Left puts the new pane beside the shell: lazygit takes 70% of the bottom row,
# the shell keeps the right 30%. --no-focus leaves OpenCode focused, as the
# Zellij layout's focus=true did.
# shellcheck disable=SC2086
"$tuios" split-window left --ratio 70 -w shell -s "$session" --cwd "$worktree" --name lazygit --no-focus -- $lazygit_cmd
