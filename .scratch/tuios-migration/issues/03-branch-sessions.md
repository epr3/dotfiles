# 03: Adopt TUIOS-native worktree sessions

**Status:** done

> Evidence: `.scratch/tuios-migration/findings/03-worktree-sessions.md`.
> Production wiring: `.config/tuios/config.d/10-dotfiles.toml`, `scripts/tuios-wt.sh`
> (linked as `~/.local/bin/tuios-wt`), `install.conf.yaml`.

## What to build

Replace the Worktrunk multiplexer integration with TUIOS's native worktree handling: `tuios worktree new` creates the worktree and its dedicated session, the sibling worktree convention is preserved via the `[worktree] path` template, session names use a collision-resistant repo+branch encoding, and existing sessions are reused untouched. Worktrunk itself is retired in ticket 05 after validation. See the spec's Amendments section (2026-11-25 user decision) and the shared notes: /private/var/folders/9m/gz359d257bzc6w13j1frt4q80000gn/T/opencode/tuios-migration-notes/worktrees-notes.md

## Acceptance criteria

- [x] Exercise the TUIOS-native flow against an isolated daemon and temporary sessions: `tuios worktree new` with the sibling-convention `[worktree] path` template, correct create-or-reuse, targeting the correct client or failing clearly when unsafe.
- [x] Sessions named with a collision-resistant repo+branch encoding via `--name`; TUIOS's derived `<repo>-<branch>` naming (every `/` becomes `-`) is lossy and must not be relied on. Distinct repositories and branches never collide.
- [x] New sessions start in the intended worktree with OpenCode above lazygit and a shell, preserving current proportions where practical.
- [x] Reusing a session does not restart programs or rearrange its panes; hand-started sessions in existing worktrees are recognized and grouped.
- [x] Map Worktrunk's switch, list, merge, and step workflows to TUIOS-native equivalents (`worktree new`, session switching, `worktree ls` + MERGED, `ship` / `fan keep --merge`, `worktree rm`); record any workflow without a credible equivalent for user review.
- [x] Run proportionate ad hoc checks and stop for user review on material gaps; retain Zellij and Worktrunk until final validation.

## Comments

- 2026-11-26 (user decisions, from ticket 01 findings): (1) **Wrapper-only creation** — the 3-pane layout is applied by the wrapper right after `worktree new`; sessions created via the rail/dialog or a bare `worktree new` get a plain single-shell window (accepted). (2) **Accept the lossy slug** in `[worktree] path` — no sibling pre-check; loud failures for collision-prone names are acceptable. (3) **Accept the same-session multi-client switch heuristic** — do not enable `single_client`.
- Reuse the validated prototypes on this branch: `.scratch/tuios-migration/prototypes/01-session-name.sh` (identity encoding), `01-worktree-switch.sh`, `01-layout.sh`; evidence in `findings/01-session-switching.md`.
- **Scope split**: this ticket owns `.config/tuios` (including `[appearance] nvim_navigation = true` and an explicit `daemon.resume_agents = "ask"`); ticket 04 must not edit it.
- **2026-11-26 (implementation)**: production wiring landed. `~/.config/tuios` stays
  a real directory (dotbot excludes `.config/tuios` from the glob); the managed
  fragment `.config/tuios/config.d/10-dotfiles.toml` is linked into `config.d`,
  and TUIOS keeps writing its own `config.toml`. `scripts/tuios-wt.sh` (linked
  as `~/.local/bin/tuios-wt`) is the create-or-reuse entrypoint: encoded name via
  `--name`, always `--repo`, wrapper-applied 3-pane layout only after creating
  or rebuilding, untouched reuse of existing and hand-started sessions, in-pane
  client switching and attach instructions outside TUIOS.
- **Evidence**: `.scratch/tuios-migration/findings/03-worktree-sessions.md`;
  `.scratch/tuios-migration/prototypes/03-prove.sh` → **84 passed, 0 failed,
  2 skipped** against an isolated daemon; `bash -n` on both scripts and a YAML
  parse of `install.conf.yaml` pass.
- **For user review (gaps)**: LLM-generated commit messages (`ship commit` takes
  `-m`), branch deletion after merge/remove (`worktree rm` never deletes
  branches), standalone squash/rebase, `copy-ignored`, `for-each`, `prune`,
  and the experimental `promote/relocate/tether`. `ship push/pr` and
  `fan keep --merge` are mapped but not exercised (network / live agent).
  Zellij, Worktrunk and the Ghostty default are untouched.

## Blocked by

- [01: Prove safe Worktrunk session switching](01-prove-session-switching.md)
- [02: Prove automatic per-pane Neovim recovery](02-prove-neovim-recovery.md)
