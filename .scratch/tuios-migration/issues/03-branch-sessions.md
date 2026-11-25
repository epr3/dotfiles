# 03: Add branch-oriented TUIOS sessions

**Status:** ready-for-agent

## What to build

Make a Worktrunk switch create or select a dedicated TUIOS multiplexer session for the repository and branch, preserving existing sessions and the current worktree workflow.

## Acceptance criteria

- [ ] Exercise the Worktrunk-to-TUIOS flow against an isolated daemon and temporary sessions, targeting the correct client or failing clearly when unsafe.
- [ ] Distinguish repositories and branches without collisions, including same-named repositories and collision-prone branch names.
- [ ] New sessions start in the intended worktree with OpenCode above lazygit and a shell, preserving current proportions where practical.
- [ ] Reusing a session does not restart programs or rearrange its panes.
- [ ] Preserve Worktrunk shell integration, sibling worktree convention, upstream setup, commands, and the existing fetch and rebase on switch unchanged.
- [ ] Run proportionate ad hoc checks and stop for user review on material gaps; retain Zellij until final validation.

## Blocked by

- [01: Prove safe Worktrunk session switching](01-prove-session-switching.md)
- [02: Prove automatic per-pane Neovim recovery](02-prove-neovim-recovery.md)
