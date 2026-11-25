# 01: Prove safe Worktrunk session switching

**Status:** done

> The 2026-11-25 spec amendment replaces the Worktrunk hook with TUIOS's native
> worktree handling, so the checks below were run against that flow
> (`tuios worktree new` + `switch-session` + `[worktree] path`) rather than a
> Worktrunk `[post-switch]` hook. Findings:
> `.scratch/tuios-migration/findings/01-session-switching.md`.

## What to build

Demonstrate that a branch switch can safely create or reuse the correct TUIOS
multiplexer session and target the intended attached client, without disturbing
existing terminal sessions. This is a feasibility prototype, not a default
switch.

## Acceptance criteria

- [x] Verify daemon isolation before disruptive operations and exercise the flow
      with temporary sessions.
- [x] Demonstrate create and reuse, including correct client targeting with
      multiple clients and actionable failures when targeting is unsafe.
- [x] Demonstrate collision-resistant repository-and-branch identity, including
      same-named repositories, identical branches and collision-prone names.
- [x] Verify new-session detection, worktree cwd and layout initialization are
      feasible without modifying an existing session.
- [x] Record findings and consult the user if a material requirement cannot be
      met reliably; retain Zellij.

## Blocked by

- None (can start immediately)

## Comments

Prototype run against an isolated daemon (tuios 0.13.3, macOS): **96 checks
passed, 0 failed, 2 skipped**; with `PROVE_REAL_LAZYGIT=1`: **97 passed, 0
failed, 1 skipped**. Scripts in `.scratch/tuios-migration/prototypes/`
(`01-session-name.sh`, `01-layout.sh`, `01-worktree-switch.sh`,
`01-prove.sh`), findings in `.scratch/tuios-migration/findings/01-session-switching.md`.

- Isolation: own XDG_RUNTIME_DIR/STATE/CONFIG/DATA/CACHE and HOME under one temp
  dir; daemon socket verified inside it before teardown. Named daemons
  (`--server`) hit the 104-byte macOS unix-socket limit at these paths, so
  isolation is by XDG directories (as TUIOS's own tests do).
- Identity: `wt-<repo-slug>-<branch-slug>-<12 hex of sha1(repo common dir, branch)>`;
  stable across worktrees, distinct for same-named repos, `feat/x` vs
  `feat-x`, case-only and unicode names. TUIOS's derived `<repo>-<branch>` name
  is provably lossy (`feat/x` and `feat-x` collide) and is never used.
- Create/reuse: `worktree new --detach --repo --name` + three-pane
  OpenCode/lazygit/shell layout at the Zellij proportions (50% / 70%, verified
  before and after a client resize); reuse leaves pids, window ids and geometry
  identical. `worktree new` never reuses on its own; the wrapper checks first.
- Targeting: 0 clients / multiple clients outside a pane / unknown `--client`
  all fail with actionable messages; from inside a pane only the caller's client
  moves.

NOT demonstrated / for user review:

- The three-pane layout is applied by the wrapper after `worktree new`; sessions
  created from the rail or by a bare `tuios worktree new` get one window
  (`after-new-worktree` and `[worktree] setup` run before the first window).
  Ticket 03 must decide wrapper-only creation or a guarded `after-new-window`
  hook.
- With several clients showing the *same* session, TUIOS moves one client
  (most recent input, else newest attach) instead of refusing; verified it never
  moves a client of another session.
- `[worktree] path = "{{ repo_path }}/../{{ branch | sanitize }}"` reproduces the
  sibling convention, but TUIOS's `sanitize`/slug is lossier than Worktrunk's:
  `fix--retry` → `fix-retry` and `feat+x` → `feat-x` (Worktrunk keeps both).
  Existing worktrees for such branches will land at a different path.
- A real `opencode` pane was not started (markers used); lazygit was verified.
- Worktrunk's fetch/upstream rebase and upstream setup are dropped by the user's
  decision, recorded in the findings; Zellij is untouched and remains the
  fallback.
