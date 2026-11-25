# 02: Prove automatic per-pane Neovim recovery

**Status:** done

## What to build

Demonstrate automatic recovery of Neovim editing context in its original TUIOS pane after a daemon restart, without changing existing terminal sessions or the default multiplexer.

## Acceptance criteria

- [x] Verify daemon isolation before restarting it and demonstrate recovery of multiple actual Neovim sessions to their original panes.
- [x] Verify stable pane identity, restored working directories and layout, and guarded recovery only in a matching restored pane.
- [x] Verify normal Neovim exit clears recovery registration, ordinary shell startup does not launch Neovim, and stale state is handled safely.
- [x] Keep runtime state outside tracked configuration and document that unsaved edits are not guaranteed to survive.
- [x] Record findings and consult the user if reliable recovery is not feasible; retain Zellij.

## Blocked by

- None (can start immediately).

## Comments

**Result: feasible and demonstrated end to end.** 55/55 automated driver checks
passed against an isolated daemon (`tuios --server nvimproto02`, temp
XDG_RUNTIME_DIR/XDG_STATE_HOME/XDG_CONFIG_HOME; the default daemon and real
Zellij/TUIOS sessions were never touched), plus a supplementary SIGKILL crash
test. Findings: `.scratch/tuios-migration/findings/02-neovim-recovery.md`.
Prototype: `.scratch/tuios-migration/prototypes/02-*` (driver, nvim module,
guard, isolated init). Nothing wired into `.config/nvim`; production is ticket
04.

**Stable identity:** `$TUIOS_PANE_ID` equals `$TUIOS_WINDOW_ID`, the TUIOS
window UUID. It survives resurrection unchanged while the PTY id changes, so
window id - not PTY - is the per-pane key. Session files and registrations key
on it under `stdpath('state')/tuios-sessions/`; window UUIDs are not reused,
so stale files for dead panes can never match.

**Mechanism proven:** the nvim module saves an atomic `mksession` file plus a
JSON registration (pane, session, cwd, argv, session file) every 15s and on
VimEnter; a `.zshenv` guard reopens it only when `TUIOS_ENV=1`,
`TUIOS_RESTORED=1` and the registration matches that exact pane, session and an
existing non-empty session file. Both restored panes reopened automatically
with their buffers, split/tab layout and cwd. Fresh shells, including a nested
shell given a planted valid registration, did not launch nvim. A normal `:qa`
cleared registration + session file and the next restart left a shell.

**Design correction found:** on daemon shutdown Neovim exits with
`v:dying=0`, so the Zellij module's dying-based cleanup would delete the
registration and make recovery impossible. `QuitPre` is the reliable
"user quit" discriminator; cleanup keys on it, and daemon-induced exits keep
the registration.

**Not demonstrated / out of scope:** no production code or home links; no
real multi-client attach; no remote-host panes; the guard uses `jq` in the
prototype (ticket 04 should remove that startup dependency); hard-killing only
the nvim process (not the daemon) was not exercised - no VimLeavePre would run,
so the registration would persist and recover, which is the intended
crash-conservative behavior but was not tested. Unsaved buffer contents are
not recovered, only the saved editing session.
