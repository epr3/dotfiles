# 04: Restore editing and agent context in TUIOS

**Status:** done

## What to build

Restore each previously running Neovim instance automatically to its original restored pane and require confirmation before resuming OpenCode conversations.

## Acceptance criteria

- [x] Demonstrate recovery of multiple Neovim editing sessions in their original panes after an isolated daemon restart.
- [x] Guard recovery by restored-pane signal and matching identity; normal exit clears registration and ordinary shell startup does not reopen Neovim.
- [x] Handle stale recovery state safely and keep machine-local session files outside tracked configuration.
- [x] Configure and verify supported OpenCode recovery asks for confirmation rather than resuming automatically.
- [x] Explain recovery limits, including unsaved edits, and run targeted ad hoc checks.
- [x] Stop for user review on material gaps; retain Zellij until final validation.

## Comments

- 2026-11-26 (done): production Neovim module, `.zshenv` guard and navigator spec are wired and validated against an isolated daemon with the real config: 74/74 driver checks pass. Evidence in `findings/04-production-recovery.md`. `QuitPre`, not `v:dying`, is the cleanup discriminator; registration is plain text (no `jq`); state is 0700/0600 under `stdpath('state')/tuios-sessions/`. OpenCode `daemon.resume_agents` default `ask` is verified from the daemon; a real OpenCode conversation resume is not demonstrable here (needs the OpenCode integration and a hook-reported conversation id) and is recorded as unverified. Zellij config and module untouched; `nvim-pack-lock.json` gains the navigator entry on the next normal Neovim start.
- 2026-11-26 (scope split): `.config/tuios` is owned by ticket 03 (which will set `nvim_navigation = true` and an explicit `daemon.resume_agents = "ask"`); this ticket wires and verifies the Neovim and shell side only.
- 2026-11-25 (user decision): include `Tim4c/tuios-nvim-navigator` in `.config/nvim` (new spec file under `lua/nvim/plugins/`) and set `[appearance] nvim_navigation = true` in the TUIOS config, so Alt+arrows move through Neovim splits first, then TUIOS panes. Details and lazy snippet: /private/var/folders/9m/gz359d257bzc6w13j1frt4q80000gn/T/opencode/tuios-migration-notes/neovim-nav-notes.md

## Blocked by

- [01: Prove safe Worktrunk session switching](01-prove-session-switching.md)
- [02: Prove automatic per-pane Neovim recovery](02-prove-neovim-recovery.md)
