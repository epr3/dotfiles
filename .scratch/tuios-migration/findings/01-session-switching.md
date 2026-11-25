# 01 — Findings: safe TUIOS-native session switching

**Ticket:** 01 Prove safe Worktrunk session switching. The 2026-11-25 amendment
to the spec replaced the Worktrunk flow with TUIOS's native worktree handling,
so the prototype below exercises the native flow (`tuios worktree new`,
`switch-session`, `[worktree] path`). The ticket's "from the Worktrunk hook"
wording is superseded; the same safety questions are answered for the commands
that replace the hook.

**Environment:** tuios 0.13.3 (Homebrew, `/opt/homebrew/bin/tuios`), macOS
(darwin 25.x, APFS case-insensitive), bash 3.2. Isolated daemon only: its own
`XDG_RUNTIME_DIR`, `XDG_STATE_HOME`, `XDG_CONFIG_HOME`, `XDG_DATA_HOME`,
`XDG_CACHE_HOME` and `HOME` under one temp dir, with all `TUIOS_*` pane
variables unset. No user daemon, session, socket or repository was contacted.

**Scripts:** `.scratch/tuios-migration/prototypes/`

| File | Role |
|---|---|
| `01-session-name.sh` | prints the collision-resistant session name for a worktree and branch |
| `01-layout.sh` | builds the OpenCode-over-lazygit-and-shell layout in a fresh session |
| `01-worktree-switch.sh` | create-or-reuse wrapper: native `worktree new`, layout, client switch |
| `01-prove.sh` | end-to-end checks; exit status is the number of failures |

```bash
# Reproduce everything (about 3 minutes, 96 checks):
./scratch/tuios-migration/prototypes/01-prove.sh
# Include a real lazygit pane:
PROVE_REAL_LAZYGIT=1 ./scratch/tuios-migration/prototypes/01-prove.sh
```

Last runs:

- `01-prove.sh`: **96 passed, 0 failed, 2 skipped** (the optional real
  `lazygit` pane, and a note that TUIOS does not refuse a switch when several
  clients show the same session).
- `PROVE_REAL_LAZYGIT=1 01-prove.sh`: **97 passed, 0 failed, 1 skipped** — the
  extra check starts a real `lazygit` TUI in a detached pane and confirms the
  pane's process is lazygit.

---

## 1. Daemon isolation

**Result: pass.**

The harness points every XDG base directory and `HOME` at one throwaway tree
before the first command, then proves isolation:

```
PASS  daemon socket lives under the temp dir (/private/var/folders/.../tuios01-proto/rt/tuios/tuios.sock)
PASS  socket file is at the expected isolated path
PASS  pid file sits beside the isolated socket
PASS  an independent environment sees no sessions ([])
```

`tuios whoami --json` reports `daemon.socket` inside the temp dir, and the
cleanup path stops the daemon only when the socket it is about to kill still
starts with the temp dir. That check runs before `kill-server` in the trap.

The "independent environment" check runs `env -i` with a second, fresh XDG tree
and asserts `tuios ls --json` prints `[]` and exits 3 (no daemon; nothing saved).
That is the positive proof that the daemon under test is reachable only through
the temp dirs.

### Caveat: unix socket path length (macOS)

The first attempt used a *named* daemon (`--server wtproto01`) under the
approved temp tree. It failed at 106 characters:

```
failed to listen on socket: listen unix .../rt/tuios/servers/wtproto01/tuios.sock: bind: invalid argument
```

macOS `sockaddr_un.sun_path` is 104 bytes including the NUL. A named daemon adds
`/tuios/servers/<name>/tuios.sock` (35 characters for a 9-character name) to
`XDG_RUNTIME_DIR`; the default daemon adds only `/tuios/tuios.sock` (16). The
prototype therefore isolates through XDG directories with the default daemon,
which is also how TUIOS's own tests isolate themselves
(`internal/testutil/xdgisolate.go`). Ticket 03 must keep any runtime dir it
creates short, or skip `--server`.

---

## 2. Create and reuse, and client targeting

**Result: pass, with one documented heuristic (section 2.3).**

### 2.1 What `tuios worktree new` does in each case (observed)

| Case | Exit | Observed |
|---|---|---|
| New branch, `--base main`, `--detach --name <encoded>` | 0 | worktree at the sibling path from `[worktree] path`, session named by `--name`, one window, cwd = worktree. `--json` returns `branch`, `created_branch`, `path`, `repo`, `repo_root`, `session`, `session_id`, `window_id`, `pty_id`. |
| Branch exists, not checked out | 0 | Same, with `"created_branch": false`. |
| Worktree for the branch already exists | 1 | `new-worktree failed: <path> already exists.` / `Most likely cause: A worktree for this branch is already there. Attach to its session, or remove it with remove-worktree first.` — it does **not** reuse. |
| `--name` already used by another session | 1 | `new-worktree failed: session <name> already exists.` / `Choose another session name with name, or attach to the session that exists.` — and the worktree was not left on disk (asserted). |
| No `--repo`, run from another repository | 0 | It creates a worktree of the **caller's** repository. During exploration an unqualified call made a worktree in the wrong repository; it was removed at once. `01-worktree-switch.sh` always passes `--repo`. |

Because `worktree new` never reuses, the wrapper checks in this order and only
then creates:

1. a session with the encoded name exists → `switch-session` to it;
2. the branch has a worktree and TUIOS already hosts a session in it (any name,
   including one started by hand) → switch to that session;
3. the branch has a worktree but no session (a killed session) → `tuios new
   --name <encoded> --detach --cwd <worktree>`, which TUIOS recognises as a
   worktree session;
4. otherwise → `tuios worktree new <branch> --repo <repo> [--base <base>]
   --detach --name <encoded>`.

### 2.2 Create: layout and cwd

Observed for a detached session created by the wrapper (80x24 default until a
client attaches):

```
PASS  three panes (3)
PASS  opencode geometry (0 0 80 12)
PASS  lazygit geometry (70% wide) (0 12 56 12)
PASS  shell geometry (bottom right, 30%) (56 12 24 12)
PASS  opencode is focused (1)
PASS  every pane starts in the worktree (.../repos/feat-retry x3)
PASS  session is grouped under its repository (.../repos/proj)
PASS  worktree branch is reported (feat/retry)
PASS  worktree is managed by tuios (True)
```

After a real client attaches, the session resizes to the client and the
proportions hold: 64x22 → opencode 64x11 (50%), lazygit 44x11 (69%), shell
20x11 (31%). The Zellij layout's proportions are preserved.

The layout is built with three commands, not a saved template:

```bash
tuios set-window -s "$session" --name shell
tuios split-window up --ratio 50 -s "$session" --cwd "$worktree" --name opencode -- opencode
tuios split-window left --ratio 70 -w shell -s "$session" --cwd "$worktree" --name lazygit --no-focus -- lazygit
```

`up` puts the new pane above the lone shell; `left --ratio 70` puts lazygit at
70% of the bottom row and leaves the shell on the right; `--no-focus` keeps
OpenCode focused as the Zellij layout's `focus=true` did. The layout script
refuses a session that does not have exactly one window, so a retry cannot
duplicate panes.

`01-layout.sh` takes the pane programs from `TUIOS_WORKTREE_OPENCODE_CMD` and
`TUIOS_WORKTREE_LAZYGIT_CMD` (defaults `opencode`, `lazygit`). The checks use
inert `sleep` markers so pids can be compared. With `PROVE_REAL_LAZYGIT=1` the
suite also starts a real `lazygit` TUI in a detached pane and asserts the pane's
process is lazygit. A real `opencode` pane was **not** started (it would share
the machine's OpenCode state); the pane command is the same argv Zellij runs.

### 2.3 Reuse: nothing restarts, nothing moves

With one client attached:

```
PASS  reuse finishes (0)
PASS  the same client still shows the session (client-1795633440891167000)
PASS  reuse keeps the panes and geometry
PASS  reuse keeps every pane's pid (28704 28715 28717)
PASS  reuse keeps three panes (3)
PASS  the marker process survived reuse (28715)
PASS  switching to another branch moves the client
PASS  switching back does not restart the programs (28704 28715 28717)
PASS  switching back does not rearrange the panes
```

The marker is a `sleep 3000` in the opencode pane; its pid is identical after
the reuse call and after switching to another branch's session and back. Window
ids and geometry are identical too.

### 2.4 Client targeting

| Situation | Observed |
|---|---|
| No attached client | `switch-session failed: no client is attached to switch.` / `Fix: run 'tuios attach'.`, exit 1 |
| One attached client, no `--client` | That client moves |
| Two clients on different sessions, called outside a pane | `several clients are attached, so the one to switch must be named.` / `Name the session the client shows with -s, or the client with --client.` / `Fix: run 'tuios list-clients'.`, exit 1 |
| `--client <id>` | Only that client moves |
| Unknown `--client` | `no attached client has id client-000.` / `Available: client-…, client-…`, exit 1 |
| From inside a pane, two clients on different sessions | Only the client showing the pane's session moves; the other does not |
| From a pane whose session has no client | `no client is attached to this pane's session, <name>.` (observed in earlier exploration) |
| Several clients showing the *same* session | **No refusal**: one client moves. See the caveat below. |

The in-pane case is the one the wrapper relies on: it runs inside the pane the
user typed in, so `switch-session <name>` without `--client` targets that
pane's client. Verified with two clients on different sessions: the caller's
client moved and the other stayed.

Caveat — several clients on one session: `switchTarget` in
`internal/session/verb_switch_session.go` resolves `-s` and pane-derived
targets through `findTUIClient` (`internal/session/daemon_command.go`), which
picks the non-view-only client with the most recent input, else the newest
attach; it does not refuse. In the check, two clients showed the pane's session
and the **newest-attached** client moved (the harness feeds no keystrokes, so
the input timestamps tie and the attach-sequence tie-break decides). The safety
properties that matter held: exactly one client shows the new session and no
client on another session moved. With real typing the input timestamp makes the
terminal the user typed in the one that moves. This is adequate but it is a
heuristic, not a guarantee — worth a note in ticket 03 (the `single_client`
daemon option enforces one client per session if desired).

---

## 3. Collision-resistant repository and branch identity

**Result: pass.**

### Encoding (adopted by `01-session-name.sh`)

```
repo identity   = canonical path of `git rev-parse --path-format=absolute --git-common-dir`
                  (shared by every worktree of the repository, distinct per repository)
branch identity = the branch name, byte for byte
digest          = first 12 hex characters of SHA-1 over "<repo identity>\n<branch>"
                  (git hash-object --stdin; 48 bits)
label           = "wt-" + slug(repo dir name) + "-" + slug(branch), capped at 48 chars
                  slug: every run of characters outside [A-Za-z0-9._-] becomes "-"
session name    = <label>-<digest>      e.g. wt-proj-feat-retry-32a1899d423e
```

The readable part is cosmetic. Uniqueness rests only on the digest, so
sanitization and truncation cannot collapse two identities, and the name is
restricted to `[A-Za-z0-9._-]` and always starts with `wt-`.

### Checks

| Case | Result |
|---|---|
| Same repo and branch computed from the main checkout and from the linked worktree | identical: `wt-proj-feat-retry-32a1899d423e` both times |
| Same-named repositories in different paths, same branch | `wt-proj-main-5e11f8c3d8cf` vs `wt-proj-main-004f5adf98b0`; labels identical, digests differ |
| `feat/x` vs `feat-x` in one repo | labels both `wt-proj-feat-x`, names differ (`…-e428d0bc35a7` for `feat/x`) |
| Case-only branches `Case` / `case` | differ, and still differ after lowercasing the whole name |
| Name shape | matches `^wt-[A-Za-z0-9._-]+-[0-9a-f]{12}$`; no `/`, no space |
| Repo directory with a space and non-ASCII characters (`üñí repo`) | safe ASCII name |
| Unicode branch `üñí` (git accepts it) | safe ASCII name |
| Branch beginning with `-` | git itself rejects the ref; the script still returns a safe `wt-…` name |
| Two same-named repos + same branch created end to end | two sessions, distinct names, panes in their own worktrees |

### Why TUIOS's derived name is not used

`tuios worktree new` without `--name` names the session `<repo>-<branch>` with
every `/` turned into `-`. With a nested `[worktree] path` template (so the two
branches get different directories and only the name can collide):

```
$ tuios worktree new feat/x --repo <sib> --detach
Created session 'sib-feat-x'.
$ tuios worktree new feat-x --repo <sib> --detach
new-worktree failed: session sib-feat-x already exists.
```

With `--name` from the encoding, both succeed
(`wt-sib-feat-y-…` and a different digest for `feat-y`).

The wrapper therefore always passes `--name`. A session created by a bare
`tuios worktree new` or from the rail is still recognised as a worktree session,
but it carries the lossy name; ticket 03 should route creation through the
wrapper (or a hook) so the name is always supplied.

### Why not raw names

TUIOS accepts spaces, unicode, colons, quotes, `$` and backticks in session
names; `/` is refused ("a session name is also the name of its state file"), and
a leading `-` is parsed as a flag. Also, on the default case-insensitive APFS
volume, sessions `CaseOnly` and `caseonly` were both live in `tuios ls` but only
`CaseOnly.json` existed in the state directory — the names share one state file.
The digest makes case-only identities differ in characters, not just case, so
this cannot happen with encoded names.

---

## 4. New-session detection and layout initialization

**Result: pass.**

- `switch-session --create --json <name>` reports `"created": true` the first
  time and `"created": false` with `"already": true` afterwards. The daemon
  creates the session with `--cwd` and switches the client to it. It cannot be
  used with no client attached (same refusal as above), and it creates a
  one-window session, so the wrapper does not use it for the layout path.
- `tuios ls --json` is the existence check. Names are resolved exactly by the
  daemon: with sessions `probe` and `probe-2` present, `switch-session probe`
  moved the client to `probe`, not to the longer prefix match.
- The wrapper's own lookup matches the whole name (`grep -Fx`) on the
  `"name"` line; the name charset makes that exact.
- The layout is applied only on the create path. Reuse produced identical window
  ids, geometry and pids (section 2.3), so an existing layout is never
  rearranged and no program is restarted.

### The hook cannot build the layout

`after-new-worktree` runs "after `git worktree add` and before the session's
first window starts" (docs/HOOKS.md), so it cannot split panes. `[worktree] setup`
also runs before the first window. The three-pane layout therefore has to be
applied by the caller after `worktree new --detach` returns (what the wrapper
does), or by a guarded `after-new-window` hook. Which one to standardise is a
ticket-03 design decision; this prototype proves the caller-side sequence.

---

## 5. Worktree recognition and hand-started sessions

**Result: pass.**

A session created by the wrapper with a custom name inside a Worktrunk-style
sibling worktree is recognised and grouped without running any extra command:

```json
"dir": "feat-retry",
"branch": "feat/retry",
"worktree": {
  "repo": "proj",
  "repo_root": ".../repos/proj",
  "branch": "feat/retry",
  "path": ".../repos/feat-retry",
  "base": "main",
  "start_commit": "…",
  "managed": true
}
```

`tuios worktree ls --json` lists it with `managed: true`, `session`, `repo`,
`branch` and `path`. A session started by hand with `tuios new --cwd <worktree>`
is recognised too (its `worktree.path` is reported), and the wrapper selects it
instead of creating a duplicate. After a session is killed while its worktree
remains, the wrapper rebuilds a session in the existing worktree; it stays
recognised and the layout is restored (three panes, cwd correct).

---

## 6. The `[worktree] path` template and the sibling convention

Worktrunk's active convention is
`worktree-path = "{{ repo_path }}/../{{ branch | sanitize }}"`. TUIOS accepts the
same string as `[worktree] path` (it documents the variables as Worktrunk's and
`| sanitize` as an alias of `| slug`), and the prototype uses it verbatim.
Verified: repo at `repos/proj` + branch `feat/retry` → `repos/feat-retry`
(a sibling of the main checkout), `repos/other/proj` → `repos/other/shared-topic`.

Differences from Worktrunk's own sanitizer, measured:

| Branch | TUIOS `| sanitize` directory | Worktrunk `sanitize` (only `/` and `\` → `-`) |
|---|---|---|
| `feat/retry` | `feat-retry` | `feat-retry` |
| `fix--retry` | `fix-retry` | `fix--retry` |
| `feat+x` | `feat-x` | `feat+x` |

So branches containing characters outside `[A-Za-z0-9._/-]` get a different
directory name than Worktrunk gave them. Existing worktrees for such branches
will not be found at the old path; TUIOS will create a new one. This is cosmetic
for ordinary branch names and loud otherwise, but it is a divergence to accept
explicitly (raise with the user; alternatively `git worktree add` those worktrees
at the TUIOS path before switching).

Also loud: `feat/x` and `feat-x` map to the *same* directory with this template.
The second creation fails (`<path> already exists`), it never silently reuses the
wrong worktree or session.

---

## 7. What the native flow covers, and what it does not

Covered and exercised here: creating a worktree and its session in one step
(`worktree new`), starting in the worktree, the three-pane layout, create-or-
reuse, switching the calling client, listing with worktree metadata and the
MERGED column (`worktree ls --json`), and recognition of hand-started sessions.

Not exercised here, for ticket 03: `worktree rm`, `worktree diff`, `ship`,
`fan` and `fan keep --merge`, the rail's "New worktree…" path, and the mapping
of `wt step`/`wt merge`/list workflows. The spec requires surfacing any
Worktrunk workflow without a credible TUIOS equivalent rather than silently
dropping it.

Dropped by the user's decision (2026-11-25): the post-switch `git fetch && git
rebase <upstream>` and the `--set-upstream-to` pre-start hook. TUIOS never
fetches; nothing in this prototype changes that.

---

## 8. Gaps, caveats, and what was not demonstrated

1. **Layout only through the wrapper.** A session created from the rail or by a
   bare `tuios worktree new` gets one shell window, not the three-pane layout.
   `after-new-worktree` and `[worktree] setup` run before the first window, so
   ticket 03 must either keep creation inside the wrapper or add a guarded
   `after-new-window` hook.
2. **Same-session multi-client is a heuristic** (section 2.4). TUIOS moves one
   client (last input, else newest attach) instead of refusing. Not exercised
   with real keystrokes in an attached terminal; the tie-break was observed, the
   input-recency rule is source-cited.
3. **Real TUIs.** `lazygit` was verified in a detached pane; a real `opencode`
   pane was not started (shared machine state), only its argv.
4. **Sibling template is lossy for `/` vs `-` and for other punctuation**
   (section 6) — always a loud failure, never a wrong reuse.
5. **macOS only.** Linux/Windows path and socket behaviour was not exercised.
6. **Named daemons** were abandoned for the socket-path-length reason in
   section 1; isolation through XDG directories was verified instead.
7. **No maintained test suite.** Per `docs/adr/2026-10-04-no-maintained-dotfiles-test-suite.md`,
   the checks are ad hoc: the harness above, `bash -n` on every script, and a
   config-parse check made through TUIOS itself (`tuios get-config worktree.path`
   in the isolated daemon prints the template back; `config files` lists the
   isolated file). A standalone TOML parser was not available on this machine
   (python3 3.9 has no `tomllib`).
