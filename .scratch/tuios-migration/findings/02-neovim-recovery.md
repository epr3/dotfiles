# 02 - Automatic per-pane Neovim recovery in TUIOS

**Status:** done - feasible, proven end to end against an isolated daemon.
**Date:** 2026-11-25
**Environment:** macOS (darwin 25.x), TUIOS 0.13.3 (Homebrew, commit 135eb829),
Neovim 0.12.6, jq + zsh 5.9. Isolated daemon `nvimproto02`.
**Scope:** feasibility prototype for ticket 02 only. Nothing is wired into
`.config/nvim`, the default multiplexer, home links or Zellij; production
integration is ticket 04.

**Result:** 55/55 automated driver checks passed, twice consecutively after
the final change, plus one supplementary SIGKILL crash test. Recovery behaves as the spec proposed, with one design
correction discovered during the work: **`v:dying` is not a usable
"editor was killed" signal in TUIOS; `QuitPre` is.**

## Verdict per acceptance criterion

| # | Criterion | Verdict | Key evidence |
| --- | --- | --- | --- |
| a | Isolated daemon verified; 2+ real nvim panes on different files/cwds | pass | socket/pid/state paths inside temp dirs; 2 panes, 2 registrations, 2 session files |
| b | Daemon kill + resurrect reopens both nvim in original panes with buffers/layout/cwd; stable identity | pass | window ids identical, PTY ids changed, `action=exec` twice, `winlayout()` row + 2 tabs, cwds restored |
| c | Fresh non-restored shell does not launch nvim; recovery only in restored pane with matching file | pass | fresh + nested shells log `skip-not-restored` even with a matching registration planted |
| d | Normal nvim exit clears registration | pass | `:qa` -> `quit=true`, registration and session file removed; next restore leaves a shell |
| e | Stale/corrupt/mismatched recovery state handled safely | pass | corrupt, missing session, foreign pane id, foreign session all skip; no crash, no wrong-pane launch |
| f | Document that this restores the editing session, not unsaved contents | pass | "Limits" section below |

## Identity design: TUIOS window id, not PTY id

Inside a TUIOS pane (0.13.3) the environment contains:

```
TUIOS_ENV=1
TUIOS_PANE_ID=06fe8759-7577-4b33-8f49-c8d4c9f7c7c5
TUIOS_WINDOW_ID=06fe8759-7577-4b33-8f49-c8d4c9f7c7c5
TUIOS_PANE_TTY=/dev/ttys005
TUIOS_SESSION=work
```

- `TUIOS_PANE_ID` and `TUIOS_WINDOW_ID` are the same value: the
  **TUIOS window id (a UUID)**. `TUIOS_PANE_TTY` is a device path, not an
  identity, and no PTY UUID is exposed.
- TUIOS resurrection restores the saved window id and allocates a new PTY
  (upstream `internal/session/daemon_resurrect.go`, cited in the shared
  research notes). The prototype confirmed it:

```
PASS  pane A keeps its window id across resurrection (4953c45e-... == 4953c45e-...)
PASS  pane B keeps its window id across resurrection (edbca982-... == edbca982-...)
PASS  pane A pty id changes across resurrection (f97a1f29-... != cd279e60-...)
PASS  pane B pty id changes across resurrection (5ec8c2ba-... != 17de5078-...)
```

So the per-pane key is **`$TUIOS_PANE_ID`** (falling back to
`$TUIOS_WINDOW_ID`). It is stable across clean shutdown (`kill-server`) and
across SIGKILL of the daemon. Window ids are UUIDs, so a closed pane's id is
not reused; a stale registration can never match a later, different pane.
Session name/id are stable too but are only used as a secondary check.

## Mechanism proven

Prototype files in `prototypes/02-*`:

1. `02-tuios-session.lua` (adapted from
   `.config/nvim/lua/nvim/zellij-session.lua`):
   - guard: only with `TUIOS_ENV=1` and a pane id;
   - session file `<stdpath('state')>/tuios-sessions/<pane>.vim`, saved
     with `mksession!` to a temp file then renamed (atomic, so a restored
     shell can never read a half-written session);
   - registration `.../<pane>.json`:
     `{version, pane, session, cwd, session_file, argv, updated}`;
   - save + re-register on `VimEnter` and every 15 s (same cadence as the
     Zellij module);
   - exit: `QuitPre` marks a user-initiated quit. `VimLeavePre` then deletes
     registration + session file on a user quit, and saves/re-registers
     otherwise (pane died with the daemon). `v:dying` is **not** used.
2. `02-tuios-recover.zsh` - shell-startup guard intended for `~/.zshenv`:
   - requires `TUIOS_ENV=1`, a pane id, `TUIOS_RESTORED=1` and a readable
     registration for **this** pane;
   - validates registration pane id, session name, non-empty session file and
     an executable argv[0]; runs the recorded argv directly (no `eval`);
   - `unset TUIOS_RESTORED` before doing anything else, so a nested shell in
     the same pane can never recover twice;
   - on any validation failure it logs and returns, leaving the shell usable.
3. `02-init.lua` - isolated Neovim init used only by the experiment.
4. `02-driver.sh` - the reproducible end-to-end experiment (creates its own
   daemon, XDG dirs, panes, restarts and cleanup).

### The `v:dying` finding

The Zellij module treats `vim.v.dying ~= 0` as "the pane died". In TUIOS,
daemon shutdown ends the pane in a way Neovim reports as an ordinary exit:

```
# daemon killed while nvim was running
nvim-leave pane=... dying=0 exiting=1 quit=false enabled=true
# user typed :qa
nvim-quit-pre pane=...
nvim-leave pane=... dying=0 exiting=0 quit=true enabled=true
```

Using `v:dying` deleted the registration on every daemon shutdown, so
recovery could never fire. `QuitPre` fires only for real quit commands and is
the validated discriminator. A SIGKILL crash test also kept the registration
(no `QuitPre`).

## Evidence per criterion

Fresh isolated daemon; no client ever attached; commands issued with
`tuios send-text`/`send-keys`. Full transcript is reproducible with the
driver; trimmed output below.

### a. Isolation and two real Neovim panes

```
XDG_RUNTIME_DIR=/tmp/tuios02rt
XDG_STATE_HOME=/private/var/folders/.../opencode/tuios02-run/state
XDG_CONFIG_HOME=/private/var/folders/.../opencode/tuios02-run/config
TUIOS_SERVER=nvimproto02
pane A=4953c45e-0d45-4209-bb91-1da75985b53c
pane B=edbca982-9be9-4b4b-ab39-db139602086a
PASS  daemon socket is inside the temp XDG_RUNTIME_DIR (/tmp/tuios02rt/tuios/servers/nvimproto02/tuios.sock)
PASS  daemon pid 14157 from the isolated pid file is alive
PASS  every listed session reports the isolated server nvimproto02
PASS  named-daemon state is inside the temp XDG_STATE_HOME (.../state/tuios-servers/nvimproto02/tuios/daemon.log)
A registration: {"pane":"4953c45e-...","session":"recover","cwd":".../work/a","argv":[".../nvim","-u",".../02-init.lua","-S",".../4953c45e-....vim"]}
B registration: {"pane":"edbca982-...","session":"recover","cwd":".../work/b","argv":[...]}
```

Isolation notes:
- `tuios daemon` shows no `--server` in `ps` (the server is selected by
  `TUIOS_SERVER`/socket path), so isolation was asserted by socket path, pid
  file and the `server` field of `tuios ls --json`, not by argv.
- `XDG_RUNTIME_DIR` had to be short (`/tmp/tuios02rt`): with a long temp path
  the unix socket bind fails with `bind: invalid argument` (macOS ~104-char
  path limit). State/config stayed in the approved opencode temp directory.
- The other agent's default-daemon session (`lay2`) was visible in `ps` and was
  never touched.

Session files after 17 s (one 15 s autosave tick):

```
=== A (vsplit) ===
cd .../work/a
badd +1 alpha.txt
badd +1 alpha2.txt
vsplit
=== B (tabnew) ===
cd .../work/b
badd +1 beta.txt
badd +1 beta2.txt
tabnew
```

### b. Daemon kill -> resurrection: automatic reopen, original panes

```
PASS  registration survives daemon shutdown (A/B)
PASS  pane A keeps its window id across resurrection (4953c45e-... == 4953c45e-...)
PASS  pane B keeps its window id across resurrection (edbca982-... == edbca982-...)
PASS  pane A pty id changes across resurrection (f97a1f29-... != cd279e60-...)
PASS  pane B pty id changes across resurrection (5ec8c2ba-... != 17de5078-...)
PASS  pane A process is a new shell process (14293 != 14158)
PASS  pane A working directory is restored (.../work/a)
PASS  pane B working directory is restored (.../work/b)
PASS  restored pane A guard chose exec (1 == 1)
PASS  restored pane B guard chose exec (1 == 1)
```

One full run observed the registration transiently absent at the instant
`kill-server` returned, while the following restore still found it and recovered
(`action=exec`). Nvim's exit work can finish just after the daemon stops, so the
driver now allows a short grace period before asserting. This does not affect
recovery: the guard reads the file only after the daemon is back.

State read back from inside each recovered nvim
(`[getcwd(), expand('%:p'), tabpagenr('$'), string(winlayout()), buffers]`):

```
A: cwd=.../work/a  current=alpha2.txt  tabs=1  winlayout=['row', [['leaf',1000],['leaf',1001]]]
   buffers=[alpha.txt, alpha2.txt]
B: cwd=.../work/b  current=beta2.txt  tabs=2  winlayout=['leaf',1001]
   buffers=[beta.txt, beta2.txt]
```

### c. Guards

```
PASS  a fresh shell logged skip-not-restored
PASS  a third, fresh pane exists (e3830f9b-...)
PASS  fresh pane C does not run nvim
PASS  fabricated registration matches pane C
PASS  non-restored pane with a matching registration does not launch nvim
PASS  non-restored pane logged skip-not-restored
```

The last three are the strong form: a **valid** registration and session file
were planted for pane C, then an ordinary nested `zsh` was started in C. Because
`TUIOS_RESTORED` was unset, the guard refused. This also proves the one-shot
behavior: the guard unsets `TUIOS_RESTORED` so nested shells cannot relaunch nvim.

### d. Normal exit clears registration

```
# typed into recovered nvim in pane A
:qa
PASS  normal :qa removed the registration
PASS  normal :qa removed the session file
PASS  normal exit was reported as a user quit
PASS  normal exit ran the quit branch
```

On the following restarts, pane A restored to a plain shell
(`skip-no-registration`) while pane B's editor reopened.

### e. Stale state

Pane C (restored shell) was used as the target for each case; each restart left
C a shell, never a wrong-pane editor, and never crashed:

```
PASS  corrupt registration: restored pane C stays a shell      (action=skip-corrupt)
PASS  corrupt registration launched no nvim
PASS  pane B still recovers after a sibling pane's corrupt state
PASS  pane A stays a shell: its editor was closed normally
PASS  missing session file: pane C stays a shell               (action=skip-missing-session)
PASS  foreign pane identity: pane C stays a shell              (action=skip-identity-mismatch)
PASS  foreign session: pane C stays a shell                    (action=skip-session-mismatch)
PASS  stale registration for a nonexistent pane never fires
```

Observed guard decision tally from the run:

```
1 guard pane=4953... restored= action=skip-not-restored
1 guard pane=4953... restored=1 action=exec
5 guard pane=4953... restored=1 action=skip-no-registration
2 guard pane=e383... restored= action=skip-not-restored
1 guard pane=e383... restored=1 action=skip-corrupt
1 guard pane=e383... restored=1 action=skip-identity-mismatch
1 guard pane=e383... restored=1 action=skip-missing-session
2 guard pane=e383... restored=1 action=skip-session-mismatch
1 guard pane=edbc... restored= action=skip-not-restored
6 guard pane=edbc... restored=1 action=exec
```

Written behavior (also in the guard source):
- corrupt JSON -> skip, leave the shell; the next real nvim start in that pane
  atomically replaces the file, so it self-heals;
- missing/empty session file -> skip;
- registration whose `pane` field differs from `$TUIOS_PANE_ID` -> skip
  (a file copied to the wrong pane can never launch there);
- session name mismatch -> skip (a renamed session does not reuse another
  session's editor);
- a registration for a pane that no longer exists is never consulted; the
  orphan file is harmless because TUIOS window ids are UUIDs and are not
  reused (pruning is a ticket-04 nicety);
- closing one pane via TUIOS while nvim runs (not the daemon) leaves an orphan
  registration for the same reason: no `QuitPre`, window id gone, never matches.

### f. Limits of recovery

Recovery restores **the saved editing session**: listed buffers and their
files, window splits, tabs, current file, current working directory and the
options `mksession` records. It does **not** restore unsaved buffer contents,
undo history not saved by the session, terminal buffers, scrollback, or any
other program in the pane. This matches the spec and the predecessor Zellij
behavior; unsaved edits are still lost on a daemon restart.

## Supplementary: SIGKILL crash (not just clean shutdown)

```
kill -9 <daemon pid>
after-sigkill-reg: .../<pane>.json .../<pane>.vim      # kept
orphan-nvim: 0                                         # pane processes ended
[restart] windows: {"id":"38ee68fc-...","pty":"caef63c9-...","cwd":".../work/a"}
guard pane=38ee68fc-... restored=1 action=exec
pane capture: alpha.txt   1,1   All
```

## Prototype boundaries / notes for ticket 04

- The experiment uses `nvim -u 02-init.lua` so the user's `.config/nvim` is
  untouched. Production should load the module from `init.lua` (as the Zellij
  module does) and register argv **without** `-u`; the session path is
  deterministic from the pane id, so no `--cmd` flag is needed (unlike Zellij).
- The guard is simulated with `ZDOTDIR` pointing at a prototype `.zshenv` that
  sources the real `~/.zshenv` first. TUIOS does not set `ZDOTDIR` itself, and
  restored shells inherit the daemon environment, so the production change is
  to append the guard to `~/.zshenv` after PATH setup.
- The guard currently depends on `jq` (present on this machine). Production
  should avoid a startup dependency, e.g. write the registration in a simple
  line format the shell can parse with `read`, or parse with a small bundled
  helper. This is a prototype choice, not a TUIOS limitation.
- Registration files are written with the user umask (observed 0644). They
  contain paths and an argv, no secrets; the guard only executes the recorded
  argv from the user's own state dir. Ticket 04 should create the directory
  0700 (nvim's `stdpath('state')` subtree) and may additionally require
  argv[0] to resolve to `nvim`.
- There is no TUIOS restore/respawn hook for arbitrary programs (confirmed in
  the docs research); the `TUIOS_RESTORED=1` + shell-startup pattern is the
  supported mechanism.
- Keep `XDG_RUNTIME_DIR` short; a deep dotfiles/state path can exceed the
  unix-socket path limit (this is why the driver uses `/tmp/tuios02rt`).
- Validated only on TUIOS 0.13.3 / Neovim 0.12.6 / macOS.

## Checks run

- `bash -n prototypes/02-driver.sh` - pass.
- `nvim --headless -u NONE -c "lua assert(loadfile(...))"` for
  `02-tuios-session.lua` and `02-init.lua` - pass.
- `zsh -n prototypes/02-tuios-recover.zsh` - pass.
- `prototypes/02-driver.sh` - 55 PASS, 0 FAIL, exit 0.
- Supplementary SIGKILL test - pass (above).
- Not run: any home-link/install step, anything touching the default daemon or
  real Zellij sessions (out of scope and forbidden for this ticket).

## Reproduce

```
cd .scratch/tuios-migration/prototypes
./02-driver.sh > /tmp/tuios02-results.log 2>&1   # ~2.5 min; redirect OUTSIDE the run dir
grep -E '^(PASS|FAIL|RESULT)' /tmp/tuios02-results.log
```

The driver creates `/tmp/tuios02rt` (runtime) and
`<opencode temp>/tuios02-run/{state,config,work,protozdot,env}`, and stops only
its own `nvimproto02` daemon. Override with `TUIOS02_BASE` / `TUIOS02_RT`.
Do not redirect the log into the run dir: the driver wipes it at setup.
