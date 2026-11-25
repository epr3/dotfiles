# 03 — Findings: TUIOS-native worktree sessions

**Ticket:** 03 Adopt TUIOS-native worktree sessions. Production wiring on top of
ticket 01's validated prototypes: the managed config fragment, the create-or-
reuse wrapper, and the end-to-end checks against an isolated daemon.

**Environment:** tuios 0.13.3 (Homebrew, `/opt/homebrew/bin/tuios`), macOS,
bash 3.2. Isolation is the default daemon with fresh `XDG_RUNTIME_DIR`,
`XDG_STATE_HOME`, `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_CACHE_HOME` and
`HOME` under `/private/var/folders/.../opencode/tuios03-prove`. The socket path
(99 bytes) was checked against macOS's 104-byte `sun_path` limit before any
disruptive operation; no named `--server` daemon is used (see ticket 01 §1).
No user daemon, session, socket or repository was contacted.

**Deliverables:**

| File | Role |
|---|---|
| `.config/tuios/config.d/10-dotfiles.toml` | managed TUIOS settings (worktree path template, `nvim_navigation`, `resume_agents`) |
| `scripts/tuios-wt.sh` | create-or-reuse branch-session wrapper, linked as `~/.local/bin/tuios-wt` |
| `install.conf.yaml` | excludes `.config/tuios` from the directory glob, links the fragment and the wrapper |
| `.scratch/tuios-migration/prototypes/03-prove.sh` | end-to-end checks (exit status is the number of failures) |

```bash
# Reproduce (about 2–3 minutes, 84 checks):
./scratch/tuios-migration/prototypes/03-prove.sh
```

Last run: **84 passed, 0 failed, 2 skipped** (skips: a live `fan keep --merge`
agent harness, and `ship push/pr`, which send work off the machine).

---

## 1. Managed config and the dotfiles coexistence pattern

**Result: pass.**

TUIOS writes `~/.config/tuios/config.toml` itself, so the whole directory is
**not** linked. Dotbot's `.config/*` glob excludes `.config/tuios`, and two
explicit links replace it:

```yaml
~/.config/tuios/config.d/10-dotfiles.toml:
  path: .config/tuios/config.d/10-dotfiles.toml
  glob: false
~/.local/bin/tuios-wt:
  path: scripts/tuios-wt.sh
  glob: false
```

`~/.config/tuios` and `config.d` stay real directories, so TUIOS's own
`config.toml`, `layouts/` and any machine-local `config.d` file (for example
`50-hosts.toml`) do not land in this checkout. This is the documented
"Example: a dotfiles layout" shape from
<https://tuios.dev/docs/config-files>, using `config.d` instead of a
`config.toml → include` line so the TUIOS-owned file needs no bootstrap edit.

Merge order (verified with `tuios config files`): `config.d` is read before
`config.toml`, and `config.toml` wins. A local override therefore belongs in
`config.toml`; the checks prove a `[appearance] nvim_navigation = false` there
beats the managed `true`, and restoring the file restores the managed value.
`tuios config origin <key>` names the winning file. The linked fragment was
byte-identical (SHA-256) before and after the daemon and the precedence checks.

Values checked through TUIOS itself:

```
worktree.path              = {{ repo_path }}/../{{ branch | sanitize }}
appearance.nvim_navigation = true
daemon.resume_agents       = ask
```

### Caveats

- **Write-back.** A `tuios set-config` change to a key set in the linked
  fragment is written back to the dotfiles checkout, because a dotfiles symlink
  is writable (the docs' read-only guarantee is for store-linked Nix files).
  Edit shared settings in the repository; use `config.toml` for local overrides.
  The check suite never calls `set-config` for a managed key and asserts the
  fragment's hash is unchanged.
- **Activation.** TUIOS hot-reloads config saves, but a change written by a pane
  waits for `tuios config apply` or a daemon restart. The config comment says so;
  the checks call `config apply` after editing `config.toml`.
- **First start.** `config.d` is read only once `config.toml` exists; TUIOS
  creates it on the first start and applies `config.d` in that same run
  (observed: `get-config` already returned the managed values).
- **No layout template.** The 3-pane layout stays scripted in the wrapper. A
  saved template lives under TUIOS-written `~/.config/tuios/layouts/`, and the
  validated `split-window` sequence is smaller and refuses to duplicate panes.
  Declarative templates remain an option if layout editing moves in-app.

## 2. The wrapper

**Result: pass.**

`scripts/tuios-wt.sh` is linked to `~/.local/bin/tuios-wt`, which is on PATH
via `.zshenv`'s appended `~/.local/bin`. The name is deliberately not `wt`:
Worktrunk's binary still exists until ticket 05.

```
usage: tuios-wt <branch> [base]
       tuios-wt --print-name <branch>
```

- The repository comes from the canonical git common dir, so running in the
  main checkout or any linked worktree resolves the same repository.
- Identity uses ticket 01's encoding: `wt-<repo-slug>-<branch-slug>-<12 hex of
  SHA-1(repo common dir, branch)>`. `--print-name` exposes it for scripts.
- Order of operations: existing encoded session → an existing session in the
  branch's worktree (hand-started included) → `tuios new --cwd` in an existing
  worktree whose session is gone → `tuios worktree new`.
- `--repo` is always passed; without it `worktree new` uses the caller's
  directory and can create a worktree of the wrong repository (ticket 01 §2.1).
- `<base>` is passed only when creating a branch; TUIOS defaults a new branch to
  HEAD, which is its model (spec user story 9).
- The layout is applied only after this wrapper creates or rebuilds a session:
  OpenCode top 50%, lazygit 70% of the bottom row, shell on the right,
  OpenCode focused, every pane in the worktree. A session that already exists
  is selected untouched.
- Inside a pane (`TUIOS_ENV` set) it runs `tuios switch-session`, which targets
  the caller's client. Outside TUIOS it prints `tuios attach <name>` instead of
  guessing a client.
- Layout programs can be overridden with `TUIOS_WORKTREE_OPENCODE_CMD` and
  `TUIOS_WORKTREE_LAZYGIT_CMD`; the checks use inert `sleep` markers.

The wrapper adds no fetch or rebase. Worktrunk's upstream setup is dropped with
it (2026-11-25 amendment).

## 3. Evidence per acceptance criterion

### 3.1 Native flow against an isolated daemon

```
PASS  daemon socket lives under the temp dir (.../tuios03-prove/rt/tuios/tuios.sock)
PASS  an independent environment sees no sessions ([])
PASS  worktree landed at the sibling path from [worktree] path (.../repos/feat-retry)
PASS  branch was created from --base main
PASS  three panes (3)
PASS  opencode geometry (top half) (0 0 80 12)
PASS  lazygit geometry (70% wide) (0 12 56 12)
PASS  shell geometry (bottom right, 30%) (56 12 24 12)
PASS  opencode is focused (1)
PASS  every pane starts in the worktree
PASS  session is grouped under its repository
```

### 3.2 Collision-resistant names

```
PASS  the name is wt- + a safe label + 12 hex (wt-proj-feat-retry-3f5edc1a66f2)
PASS  same repo and branch from a linked worktree match the main checkout
PASS  same-named repositories in different paths differ (wt-proj-main-42ef... vs ...)
PASS  their readable halves are identical; the digest separates them
PASS  feat/x and feat-x differ; their sanitized labels are identical
PASS  case-only branches differ; they stay distinct after case folding
PASS  no session with the lossy derived name exists
```

End to end, the same branch in two same-named repositories produced two
sessions with distinct names, each with panes in its own sibling worktree.
`feat/x` and `feat-x` (whose slug collide to the same directory) also got
distinct names: the wrapper hosted `feat-x`'s session in a separately made
worktree instead of colliding.

### 3.3 Reuse leaves the session alone

```
PASS  the same client still shows the session
PASS  reuse keeps the panes and geometry
PASS  reuse keeps every pane's pid (50123 50133 50135)
PASS  the marker process survived reuse (50133)
PASS  a hand-started session in the worktree is recognised
PASS  reuse selects the hand-started session (handmade)
PASS  no duplicate session was created
PASS  rebuild uses the existing worktree
PASS  rebuild restores the three-pane layout
```

### 3.4 Client targeting and actionable failure

```
PASS  the pane's client moved to the new session
PASS  the other client stayed where it was
PASS  an ambiguous multi-client switch fails: "several clients are attached, so
      the one to switch must be named" (exit 1)
PASS  a switch with no client fails: "no client is attached to switch" (exit 1)
PASS  outside TUIOS the wrapper does not attempt a switch; it prints attach
```

The accepted heuristic remains: with several clients showing the *same* session,
TUIOS moves one (most recent input, else newest attach) instead of refusing;
ticket 01 §2.4 covers the observation. `single_client` is not enabled (user
decision 3).

### 3.5 Workflow mapping

| Worktrunk | TUIOS-native | Status |
|---|---|---|
| `wt switch <branch>` (+ `--create`, post-switch Zellij tab) | `tuios-wt <branch> [base]`; session switch | exercised |
| `wt switch` fetch + upstream rebase | none — TUIOS never fetches | dropped by decision |
| `wt list` | `tuios worktree ls` (CHANGES, MERGED) and `tuios ls` | exercised (`merged` false → true) |
| `wt merge` | `tuios ship merge [--squash] -s <session>` | exercised (branch landed in main) |
| `wt merge` worktree removal | `tuios worktree rm <session>` | exercised (session and worktree gone, branch kept) |
| `wt remove` | `tuios worktree rm` (`--stash`/`--force`) | exercised (uncommitted changes refused) |
| `wt step diff` | `tuios worktree diff <session>` | exercised |
| `wt step push` | `tuios ship push` | mapped, not run (network) |
| `wt step commit` | `tuios ship commit` | mapped; **no LLM-generated message** |
| `wt step squash` | `ship merge --squash`, `fan keep --merge --squash` | mapped; no standalone squash |
| `wt step rebase` | none | dropped by decision |
| `wt step copy-ignored` | none | **gap** |
| `wt step for-each` | none (a shell loop over `worktree ls --json`) | **gap** |
| `wt step prune` | none (list MERGED, remove individually) | **gap** |
| `wt step promote/relocate/tether` (experimental) | none | **gap** |
| `wt hook` post-switch | wrapper owns the layout; TUIOS hooks have no post-switch event | design decision 1 |

Material gaps for user review: LLM-generated commit messages, branch deletion
(`worktree rm` never deletes branches; `wt remove`/merge did when merged),
standalone squash/rebase, copy-ignored, for-each, prune, and the experimental
step commands. Everything the ticket mapped as the primary switch/list/merge/
step-diff/remove flow has an exercised equivalent.

## 4. Checks run

| Check | Result |
|---|---|
| `bash -n scripts/tuios-wt.sh` | pass |
| `bash -n .scratch/tuios-migration/prototypes/03-prove.sh` | pass |
| `ruby -ryaml -e 'YAML.load_file("install.conf.yaml")'` | pass (`YAML_OK`) |
| TOML parsing via TUIOS (`config files`, `config origin`, `get-config`) | pass |
| End-to-end `03-prove.sh` against the isolated daemon | 84 pass, 0 fail, 2 skip |

Not run: bootstrap or `./install --only link` (needs separate approval — the
links above were reproduced by hand in the isolated config tree); a real
`opencode` pane (shared machine state; the layout runs the same argv as Zellij);
`tuios fan`/`fan keep --merge` (needs a live agent harness); `ship push/pr`
(network); Linux/Windows paths.

Zellij, Worktrunk, the Ghostty default and every existing home link are
untouched. Worktrunk retirement remains ticket 05.
