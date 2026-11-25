# 03: Adopt TUIOS-native worktree sessions

**Status:** ready-for-agent

## What to build

Replace the Worktrunk multiplexer integration with TUIOS's native worktree handling: `tuios worktree new` creates the worktree and its dedicated session, the sibling worktree convention is preserved via the `[worktree] path` template, session names use a collision-resistant repo+branch encoding, and existing sessions are reused untouched. Worktrunk itself is retired in ticket 05 after validation. See the spec's Amendments section (2026-11-25 user decision) and the shared notes: /private/var/folders/9m/gz359d257bzc6w13j1frt4q80000gn/T/opencode/tuios-migration-notes/worktrees-notes.md

## Acceptance criteria

- [ ] Exercise the TUIOS-native flow against an isolated daemon and temporary sessions: `tuios worktree new` with the sibling-convention `[worktree] path` template, correct create-or-reuse, targeting the correct client or failing clearly when unsafe.
- [ ] Sessions named with a collision-resistant repo+branch encoding via `--name`; TUIOS's derived `<repo>-<branch>` naming (every `/` becomes `-`) is lossy and must not be relied on. Distinct repositories and branches never collide.
- [ ] New sessions start in the intended worktree with OpenCode above lazygit and a shell, preserving current proportions where practical.
- [ ] Reusing a session does not restart programs or rearrange its panes; hand-started sessions in existing worktrees are recognized and grouped.
- [ ] Map Worktrunk's switch, list, merge, and step workflows to TUIOS-native equivalents (`worktree new`, session switching, `worktree ls` + MERGED, `ship` / `fan keep --merge`, `worktree rm`); record any workflow without a credible equivalent for user review.
- [ ] Run proportionate ad hoc checks and stop for user review on material gaps; retain Zellij and Worktrunk until final validation.

## Comments

- 2026-11-26 (user decisions, from ticket 01 findings): (1) **Wrapper-only creation** — the 3-pane layout is applied by the wrapper right after `worktree new`; sessions created via the rail/dialog or a bare `worktree new` get a plain single-shell window (accepted). (2) **Accept the lossy slug** in `[worktree] path` — no sibling pre-check; loud failures for collision-prone names are acceptable. (3) **Accept the same-session multi-client switch heuristic** — do not enable `single_client`.
- Reuse the validated prototypes on this branch: `.scratch/tuios-migration/prototypes/01-session-name.sh` (identity encoding), `01-worktree-switch.sh`, `01-layout.sh`; evidence in `findings/01-session-switching.md`.
- **Scope split**: this ticket owns `.config/tuios` (including `[appearance] nvim_navigation = true` and an explicit `daemon.resume_agents = "ask"`); ticket 04 must not edit it.

## Blocked by

- [01: Prove safe Worktrunk session switching](01-prove-session-switching.md)
- [02: Prove automatic per-pane Neovim recovery](02-prove-neovim-recovery.md)
