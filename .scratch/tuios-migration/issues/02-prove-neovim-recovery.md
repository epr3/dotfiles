# 02: Prove automatic per-pane Neovim recovery

**Status:** ready-for-agent

## What to build

Demonstrate automatic recovery of Neovim editing context in its original TUIOS pane after a daemon restart, without changing existing terminal sessions or the default multiplexer.

## Acceptance criteria

- [ ] Verify daemon isolation before restarting it and demonstrate recovery of multiple actual Neovim sessions to their original panes.
- [ ] Verify stable pane identity, restored working directories and layout, and guarded recovery only in a matching restored pane.
- [ ] Verify normal Neovim exit clears recovery registration, ordinary shell startup does not launch Neovim, and stale state is handled safely.
- [ ] Keep runtime state outside tracked configuration and document that unsaved edits are not guaranteed to survive.
- [ ] Record findings and consult the user if reliable recovery is not feasible; retain Zellij.

## Blocked by

- None (can start immediately)
