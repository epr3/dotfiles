# 04 - Restore editing and agent context in TUIOS

**Status:** done - production wiring validated end to end against an isolated daemon.
**Date:** 2026-11-26
**Environment:** macOS (darwin 25.x), TUIOS 0.13.3 (Homebrew, commit 135eb829),
Neovim 0.12.6, zsh 5.9. Isolated default daemon under a temporary HOME and
`XDG_RUNTIME_DIR=/tmp/tuios04rt`; the user's daemon, sessions and real Neovim
state were never addressed.
**Scope:** ticket 04 only. `.config/tuios` (including
`[appearance] nvim_navigation`) is ticket 03; retiring Zellij is ticket 05.
This ticket added the production Neovim module, the `.zshenv` guard, the
navigator plugin spec, and the evidence below - it did not remove or modify any
Zellij configuration. After the integration rebase, ticket 03's
`.config/tuios/config.d/10-dotfiles.toml` supplies `nvim_navigation = true`
and `resume_agents = "ask"`; this ticket neither edited nor depends on that
file for its checks.

## What changed

| File | Change |
| --- | --- |
| `.config/nvim/lua/nvim/tuios-session.lua` | New production module: per-pane session save, registration, `QuitPre` cleanup |
| `.config/nvim/init.lua` | Dispatch: TUIOS recovery wins when a TUIOS pane is detected, else the Zellij module (retained until 05) |
| `.config/nvim/lua/plugins.lua` | Declare and configure `Tim4c/tuios-nvim-navigator` (normal pack only) |
| `.config/nvim/lua/nvim/plugins/tuios-navigator.lua` | Navigator setup |
| `.zshenv` | Guarded per-pane Neovim restore after a TUIOS daemon restart |
| `.scratch/tuios-migration/prototypes/04-driver.sh` | Reproducible isolated end-to-end driver (74 checks) |

The Zellij Neovim module and all Zellij config are untouched.

## Verdict per acceptance criterion

| # | Criterion | Verdict | Key evidence |
| --- | --- | --- | --- |
| a | Multiple Neovim editing sessions recover in their original panes after an isolated daemon restart | pass | two real nvim panes on different files/cwds; same window ids, new PTY ids; both reopened automatically with buffers, split, tabs and cwd |
| b | Guard by restored-pane signal and matching identity; normal exit clears registration; ordinary shells do not reopen Neovim | pass | `TUIOS_RESTORED` + pane/session/file/executable checks; `:qa` removed registration and session; fresh and nested shells stayed shells even with a matching registration planted |
| c | Stale state handled safely; machine-local session files outside tracked config | pass | corrupt registration skipped, sibling recovery unaffected, vanished-pane registration never fires; state under `<state>/nvim/tuios-sessions` with 0700/0600 |
| d | OpenCode recovery configured/documented to ask, not auto-resume | pass (setting verified; end-to-end conversation resume not demonstrable here - see below) | daemon reports `daemon.resume_agents` default `ask`, accepted `ask,auto,off`; an explicit `ask` is read from `config.toml` |
| e | Limits explained, targeted ad hoc checks run | pass | "Limits" below; headless Lua, `zsh -n`, 74-check driver |
| f | Stop for user review on material gaps; retain Zellij until final validation | pass | no material gap found; Zellij config, module and package untouched |

## Design (as built)

- **Identity is the TUIOS window id.** Inside a pane `TUIOS_PANE_ID` equals
  `TUIOS_WINDOW_ID` (a UUID). Resurrection restores the saved window id and
  allocates a new PTY, so the PTY cannot be the key (confirmed again: window ids
  identical, PTY ids changed, pane pids replaced).
- **Enabled only inside TUIOS:** `TUIOS_ENV=1` and a pane id are required;
  `init.lua` selects the TUIOS module only when `enabled()`, otherwise the
  unchanged Zellij module. With both environments present (Zellij inside a
  TUIOS pane) TUIOS wins, because TUIOS restores a fresh shell and never
  restarts Zellij; a stub `zellij` on PATH was never invoked and no
  `zellij-sessions` state was written.
- **State under `stdpath('state')/tuios-sessions/`:** machine-local, outside
  the tracked `.config/nvim`. The directory is created/forced to 0700; the
  `<pane>.vim` session and `<pane>.reg` registration are written atomically
  (temp file + rename) and chmodded 0600.
- **Registration is fixed-order plain text** - header `tuios-nvim-session 1`,
  window id, session name, session file, Neovim executable - so the shell guard
  needs no `jq` or other JSON reader at startup. The prototype's jq dependency
  is gone.
- **15 s autosave and `VimEnter` initial save**, matching the Zellij module.
- **`QuitPre`, not `v:dying`, is the cleanup discriminator.** A daemon
  shutdown reaches Neovim as an ordinary exit with `v:dying=0`; using it would
  delete the registration on every restart. `QuitPre` fires only for a real
  quit command; then `VimLeavePre` deletes registration + session file.
  Otherwise the pane died with the daemon and the registration is saved again.
- **Shell guard in `.zshenv`:** requires `TUIOS_ENV=1`, a pane id,
  `TUIOS_RESTORED=1`, and a readable registration whose pane id matches, whose
  session name matches when `TUIOS_SESSION` is set, whose session file is
  non-empty, and whose recorded executable is executable. It unsets
  `TUIOS_RESTORED` first, so a nested shell cannot recover twice, and it
  `exec`s the recorded argv (no `eval`, no shell re-parsing). Every failure
  leaves the shell untouched.

## Evidence

Full run: `04-driver.sh` -> **74 PASS, 0 FAIL, exit 0**. Trimmed output.

### Isolation and panes

```
XDG_RUNTIME_DIR=/tmp/tuios04rt
XDG_STATE_HOME=<temp home>/.local/state
XDG_CONFIG_HOME=<temp work>/config
PASS  daemon socket is inside the temp XDG_RUNTIME_DIR (/tmp/tuios04rt/tuios/tuios.sock)
PASS  daemon pid 55831 from the isolated pid file is alive
daemon process: /opt/homebrew/bin/tuios daemon
PASS  session state is inside the temp XDG_STATE_HOME (.../state/tuios/sessions)
PASS  three panes exist in different cwds
```

The temp HOME held a copy of this repository's `.config/nvim` and a symlink to
this repository's `.zshenv`, so the driver exercised the real config, and its
own copies of the existing plugin and Mason installs (so no downloads and no
writes to real Neovim state). The one addition, the navigator plugin, was
cloned into the temp data dir. `XDG_RUNTIME_DIR` stayed short for the macOS
unix-socket path limit.

### a. Multiple Neovim sessions recover in their original panes

```
PASS  pane A registered its nvim session
PASS  pane B registered its nvim session
PASS  registration pane id equals the TUIOS window id (A) (c79e05ca-... == c79e05ca-...)
PASS  registration session name is the TUIOS session (A) (recover == recover)
PASS  registration points at the pane's session file (A) (.../c79e05ca-....vim)
PASS  registration executable is Neovim (A) (/opt/homebrew/Cellar/neovim/0.12.6/bin/nvim)
PASS  A session file restores a split
PASS  A session file keeps both buffers
PASS  B session file restores a second tab
PASS  registration survives daemon shutdown (A/B)
PASS  pane A keeps its window id across resurrection (c79e05ca-... == c79e05ca-...)
PASS  pane B keeps its window id across resurrection (efd2be64-... == efd2be64-...)
PASS  pane C keeps its window id across resurrection (fbd45355-... == fbd45355-...)
PASS  pane A pty id changes across resurrection (1db9bdf6-... != a0ed1671-...)
PASS  pane B pty id changes across resurrection (b22f526a-... != 1d690a35-...)
PASS  pane B process is a new process (59464 != 59336)
PASS  pane A/B working directory is restored
PASS  restored pane A reopened Neovim automatically
PASS  restored pane B reopened Neovim automatically
PASS  restored pane C stayed an ordinary shell
```

State read back from inside each recovered editor
(`[getcwd(), expand('%:p'), tabpagenr('$'), string(winlayout()), buffers]`):

```
A: cwd=.../work/a  current=alpha2.txt  tabs=1
   winlayout=['row', [['leaf',1000],['leaf',1001]]]
   buffers=[alpha.txt, alpha2.txt]
B: cwd=.../work/b  current=beta2.txt  tabs=2
   winlayout=['leaf',1001]
   buffers=[beta.txt, beta2.txt]
```

### b. Guards, normal exit, ordinary shells

```
PASS  restored pane with a matching registration reopens the editor
PASS  not-restored pane stays a shell
PASS  registration for another pane is refused
PASS  missing session file is refused
PASS  registration for another session is refused
PASS  non-executable editor path is refused
PASS  corrupt registration is refused
PASS  TUIOS_RESTORED is consumed even when recovery is skipped
PASS  outside TUIOS the guard does nothing
PASS  pane C with a matching registration stays a shell (TUIOS_RESTORED unset)
PASS  normal :qa removed the registration
PASS  normal :qa removed the session file
PASS  after normal exit, pane A restores to a plain shell
PASS  pane B still recovers after A closed normally
```

The pane-C checks are the strong form: a **valid registration and session file
matching pane C exactly** were planted, then an ordinary nested `zsh` ran;
without `TUIOS_RESTORED` the guard refused. After `TUIOS_RESTORED=1` the
variable was consumed (`restored=[unset]`) even when recovery was skipped.

### c. Stale state and machine-local files

```
PASS  corrupt registration leaves pane C a shell
PASS  pane B still recovers after a sibling's corrupt state
PASS  stale registration for a vanished pane is harmless
PASS  pane A remains a shell after normal exit (second restart)
PASS  session state lives outside the tracked repository
PASS  registration directory is 0700 / registration file 0600 / session file 0600
PASS  normal :qa removed the headless registration/session file
PASS  outside TUIOS no registration is written
```

Notes:
- Corrupt registration: the guard skips it, the next real editor start in that
  pane atomically replaces it.
- A registration for a window id that no longer exists is never consulted;
  TUIOS window ids are UUIDs and are not reused. Orphan `.reg`/`.vim` files
  are harmless (no pruning command is provided; they are tiny).
- A *running* editor whose pane dies with the daemon re-registers during
  shutdown by design; the corrupt-state test therefore corrupts the file after
  the shutdown has settled, which is the actual stale-state case.

### d. OpenCode agent recovery asks before resuming

```
PASS  daemon.resume_agents default is ask (ask == ask)
PASS  accepted values are ask, auto, off (ask,auto,off == ask,auto,off)
PASS  an explicit ask is honoured from config.toml (daemon.resume_agents  config.toml)
```

The isolated daemon's own option registry (`tuios list-options --json`) reports:

```json
{
  "path": "daemon.resume_agents",
  "default": "ask",
  "accepted": ["ask", "auto", "off"],
  "description": "After a daemon restart, ask to resume each pane's agent conversation, resume it, or do neither"
}
```

and with `resume_agents = "ask"` in an isolated `config.toml`, `tuios config
origin daemon.resume_agents` shows that file as the source. The documented
behaviour for `ask` is a Resume row per pane that the user answers; it does not
type anything until answered, and a kept flag that disables approvals is never
auto-resumed even under `auto`.

**Verified vs unverified, honestly:** the setting and its `ask` default are
verified from the running daemon. A real OpenCode conversation resume was **not**
demonstrated end to end: that needs the OpenCode integration installed (it
writes a plugin into OpenCode's config, which this ticket does not do) plus a
hook-reported conversation id, and the isolated temp HOME has neither. This is
a limitation of the validation environment, not a finding against the setting.
The repository's TUIOS config is ticket 03's; after integration it sets
`resume_agents = "ask"` explicitly in
`.config/tuios/config.d/10-dotfiles.toml` (verified by inspection, not edited
here).

### Navigator

``.config/nvim/lua/plugins.lua` declares `Tim4c/tuios-nvim-navigator` and
`nvim/plugins/tuios-navigator.lua` calls `setup {}`; the plugin was installed
and loaded in every pane during the driver run (normal pack only, never the
VS Code pack). The matching TUIOS side, `[appearance] nvim_navigation = true`,
is set by ticket 03 in `.config/tuios/config.d/10-dotfiles.toml` (present after
integration; not edited by this ticket).

## Limits of recovery

Recovery restores the **saved editing session**: listed buffers and their
files, window splits, tabs, the current file, the current working directory and
the options `mksession` records. It does **not** restore:

- unsaved buffer contents (the dominant limitation - match the Zellij
  behaviour and the spec);
- undo history not written by the session, terminal buffers, scrollback;
- any other program running in the pane (TUIOS starts a fresh shell);
- work done in the last few seconds before an unclean daemon kill (the 15 s
  autosave interval, plus TUIOS's own state save window).

## Checks run

- `zsh -n .zshenv` - pass.
- `nvim --headless -u NONE +'lua assert(loadfile(...))'` for
  `tuios-session.lua`, `plugins/tuios-navigator.lua`, `init.lua` and
  `plugins.lua` - pass.
- `bash -n .scratch/tuios-migration/prototypes/04-driver.sh` - pass.
- `04-driver.sh` - 74 PASS, 0 FAIL, exit 0 (headless module, guard unit
  checks, isolated daemon end-to-end, OpenCode option checks).
- Not run: any bootstrap, home-link or `./install` step; nothing touching the
  user's default daemon, Zellij sessions or real Neovim state.

## Notes / follow-ups (not blockers)

- `nvim-pack-lock.json` gains the navigator entry the next time Neovim runs
  normally; this ticket did not write the user's real Neovim data dir, so the
  lockfile update is left to that first run.
- The navigator plugin must be fetchable (GitHub) on first start until it is in
  the lockfile/plugin dir.
- The driver copies the machine's existing Neovim plugins and Mason packages
  into the temp HOME instead of downloading them; it prints a clear `BLOCKED`
  message if those directories are absent.
- The guard is intentionally silent on skip. The alternative (logging) would
  require a log destination and rotation on every shell start.

## Reproduce

```
cd .scratch/tuios-migration/prototypes
./04-driver.sh > /tmp/tuios04-results.log 2>&1   # ~3 min; keep the log outside the run dir
grep -E '^(FAIL|RESULT)' /tmp/tuios04-results.log
```

The driver creates `/tmp/tuios04rt` and
`<opencode temp>/tuios04-run/{home,config,work}`, and stops only its own
isolated daemon.
