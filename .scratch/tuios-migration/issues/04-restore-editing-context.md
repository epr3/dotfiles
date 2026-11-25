# 04: Restore editing and agent context in TUIOS

**Status:** ready-for-agent

## What to build

Restore each previously running Neovim instance automatically to its original restored pane and require confirmation before resuming OpenCode conversations.

## Acceptance criteria

- [ ] Demonstrate recovery of multiple Neovim editing sessions in their original panes after an isolated daemon restart.
- [ ] Guard recovery by restored-pane signal and matching identity; normal exit clears registration and ordinary shell startup does not reopen Neovim.
- [ ] Handle stale recovery state safely and keep machine-local session files outside tracked configuration.
- [ ] Configure and verify supported OpenCode recovery asks for confirmation rather than resuming automatically.
- [ ] Explain recovery limits, including unsaved edits, and run targeted ad hoc checks.
- [ ] Stop for user review on material gaps; retain Zellij until final validation.

## Blocked by

- [01: Prove safe Worktrunk session switching](01-prove-session-switching.md)
- [02: Prove automatic per-pane Neovim recovery](02-prove-neovim-recovery.md)
