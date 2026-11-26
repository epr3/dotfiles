# 05 — Default TUIOS, retire Zellij and Worktrunk

**Status:** done — final isolated validation passed, the default switched, and the
repository retirement is complete. Machine steps below were run after the
commits as authorized on 2026-11-26.
**Date:** 2026-11-26
**Environment:** macOS (darwin 25.x), TUIOS 0.13.3 (Homebrew, commit 135eb829),
Neovim 0.12.6, zsh 5.9.2, jq 1.8.2. Every check ran in throwaway HOME/XDG trees
with an isolated default daemon; no user daemon, session, repository, or real
Neovim state was addressed.

## Result per acceptance criterion

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| a | Complete workflow, recovery, client targeting, session reuse in an isolated daemon | pass | `03-prove.sh` 84/0/2 and `04-driver.sh` 74/0 plus the combined `05-validate.sh` pass below; all in isolated daemons |
| b | Terminal-input startup, Catppuccin Macchiato, familiar key workflows; consult before removal on a material gap | pass | config values read back from the isolated daemon (`startup.start_in_terminal_mode=true`, `appearance.theme=catppuccin_macchiato`, `keybindings.preset=zellij`, ctrl+g bindings active); Alt+arrow decision recorded below; no material gap |
| c | Switch the terminal default and retire Zellij/Worktrunk per the 2026-11-25 decision | pass | Ghostty command starts TUIOS; Zellij/Worktrunk config, package entries, nvim module, shell init, and active docs removed |
| d | Update active documentation, glossary, ownership; preserve historical ADRs; record the switch | pass | README, `.config/GLOSSARY.md`, `docs/mise-cli-ownership.md`, `docs/mise-acceptance.md`, and a new dated ADR; historical ADRs untouched |
| e | Targeted ad hoc checks, report skipped/blocked, no unapproved bootstrap/home-link changes | pass | syntax/parse/config/hygiene checks below; the authorized `./install --only link` ran only after the commits; no full bootstrap |

## Phase 1 — baseline isolated validation (before changing the default)

The production wiring from tickets 01–04 was validated first, on the branch as
received:

- `03-prove.sh`: **84 passed, 0 failed, 2 skipped** — isolation, managed config
  precedence, collision-resistant naming, create/reuse/multi-client switching,
  and the worktree workflow mapping (list, diff, merge, remove).
- `04-driver.sh`: **74 passed, 0 failed** — headless registration/cleanup,
  shell-guard decisions, three real panes, daemon restart with automatic
  per-pane Neovim reopening, ordinary shells staying shells, stale state, and
  `resume_agents=ask`.

Baseline logs: `tuios05-03-baseline.log`, `tuios05-04-baseline.log` under
the opencode temp dir.

## Phase 2 — config additions

`.config/tuios/config.d/10-dotfiles.toml` (coexistence comments unchanged)
now also sets:

```toml
[startup]
start_in_terminal_mode = true

[appearance]
theme = "catppuccin_macchiato"

[keybindings]
preset = "zellij"
```

Read back from the running isolated daemon with `tuios get-config`;
`tuios config origin keybindings.preset` names the linked fragment, and
`tuios keybinds list --json` shows the ctrl+g leader bindings (347 total
matches, 79 exact `"ctrl+g"` key entries in one run). `tuios --list-themes`
offers `catppuccin_macchiato`.

**Activation note (`tuios config apply`):** a running daemon hot-reloads
watched files, but per the documented caveat a fragment changed under the live
daemon is only guaranteed after `tuios config apply` or a daemon restart.
The combined suite calls `tuios config apply` and then asserts the values,
and also asserts the linked fragment's SHA-256 is unchanged afterwards (no
write-back occurred). Zellij's preset enables TUIOS lock mode, so keys go to
the pane until `Ctrl-g` — the same unlock-first habit the preset exists to
preserve.

## Phase 3 — Ghostty default and the Alt+arrow remaps

`command = /bin/zsh -c 'exec /opt/homebrew/bin/tuios'` replaces the Zellij
launch, keeping the `/bin/zsh -c` pattern so `.zshenv` exports apply.
Header and comments updated.

The two CSI remaps stay:

```
keybind = alt+arrow_left=csi:1;3D
keybind = alt+arrow_right=csi:1;3C
```

Reasoning: they are not Zellij-only. TUIOS binds `alt+left` and `alt+right`
(and up/down) to terminal-mode pane focus, and the Neovim navigator maps
`<A-Left>` / `<A-Right>`; Ghostty otherwise turns Option+arrow into
Alt+b/Alt+f word motion, so removing the remaps would break both. They now
deliver the real Alt-arrow keys to TUIOS and Neovim.
`macos-option-as-alt = left` is unchanged.

## Phase 4/5 — what was removed and replaced

Removed:

- `.config/zellij/config.kdl` and `.config/zellij/layouts/worktree.kdl`
  (the whole directory)
- `.config/worktrunk/config.toml` (the whole directory)
- `.config/nvim/lua/nvim/zellij-session.lua`; `.config/nvim/init.lua`
  now loads only the TUIOS recovery module
- Brewfile: `brew "zellij"` and `brew "worktrunk"`
- `.zshrc`: the Worktrunk shell-init line and its integration-order
  mentions
- README "Zellij tips" and stale `wt switch` text
- `docs/mise-cli-ownership.md` / `docs/mise-acceptance.md` entries for
  `wt` and `zellij`
- Active wording in `scripts/tuios-wt.sh` that described the
  Worktrunk/Zellij predecessors

Added/replaced:

- Brewfile: `brew "tuios"` (Homebrew ownership; comment points at the ADR)
- `.config/GLOSSARY.md`: **Multiplexer session** and **Session recovery**
  reworded for TUIOS; **Resurrect snapshot** replaced by **Session recovery**
  and **Pane recovery registration**
- `docs/adr/2026-11-26-tuios-default-multiplexer.md`: the switch decision,
  accepted gaps, recovery limits, and alternatives rejected

Historical ADRs are untouched. The only remaining `zellij` strings in active
files are the TUIOS preset name (`preset = "zellij"`, "Zellij keybinding
preset" in the README/fragment comment); the ADR necessarily names the retired
tools.

## Phase 6 — documentation

README's TUIOS workflow section describes the default, the `tuios-wt`
wrapper, `worktree ls` / `ship merge` / `worktree rm`, the sibling path
template, manual synchronization, and the recovery limits: saved editing
sessions reopen (buffers, splits, tabs, cwd) but unsaved buffer contents do
not; OpenCode resume asks for confirmation. `tuios-look-sync.nvim` is called
out as optional and not installed.

## Combined final pass — `05-validate.sh`

```
./05-validate.sh
```

It reruns `03-prove.sh` and `04-driver.sh`, then checks the final config
values, the built-in theme/preset, the Ghostty command and remaps, removal of
the retired files and package entries, the absence of unmanaged
Zellij/Worktrunk references, the docs/glossary, syntax, YAML, Lua, and
TOML-through-TUIOS. It runs 04 with a cleared XDG/HOME environment so the
driver seeds its temp HOME from the real Neovim data dir (the first combined
attempt leaked the harness's `XDG_DATA_HOME` into 04 and was blocked; fixed
in the committed script).

Final tally: 03 84 passed/0 failed/2 skipped; 04 74 passed/0 failed;
`05-validate.sh` 36 passed/0 failed/0 skipped, exit 0 (including the two
suites it reruns). The first combined attempt
also exposed harness-only assertion bugs (a whole-line theme match, an
unretried keybinding query, and a `grep -q` early exit that tripped the
script's `pipefail`); all were corrected in `05-validate.sh` and the final
run is the record.

## Code-review fixes (2026-11-26)

A final two-axis review pass changed no behavior; the isolated suite was rerun
after the changes and matched the recorded baseline exactly.

| Finding | Change |
|---|---|
| duplicated atomic write | `tuios-session.lua` shares one `publish()` helper (set `rw-------`, rename, delete on failure) between `write_atomic()` and `save()`; file modes and failure cleanup are unchanged |
| repeated dash trimming | `scripts/tuios-wt.sh` trims only in `trim_dashes()`; labels are byte-identical (differential check against the previous script over 150 repo/branch cases, including the 48-character truncation edges: 0 differences) |
| misleading `show()` | renamed `switch_or_attach()`, takes the session name as a parameter; callers no longer reassign the global `$name` |
| hand-parsed JSON | `tuios ls --json` and `tuios worktree ls --json` are read with `jq` (declared in the Brewfile), NUL-separating fields; a failed query still means "no session" |
| registration comments | `.zshenv` and the module name each other's exact function (`_tuios_restore_nvim`, `register`); the deliberate cross-language duplication is unchanged |
| inconsistent pack lock | `nvim-pack-lock.json` gains `tuios-nvim-navigator` (`e52540c34f638f56d0bb31dec0d9556af48250d4`, HEAD from `git ls-remote`) and drops the obsoleted `vim-tmux-navigator`; declarations verified against `plugins.lua` |
| README workflow list | documents `tuios worktree diff <session>` |

Revalidation after the fixes: `03-prove.sh` 84 passed/0 failed/2 skipped,
`04-driver.sh` 74 passed/0 failed, `05-validate.sh` 36 passed/0 failed/0
skipped (exit 0). `bash -n`, `zsh -n`, YAML, Lua, and the lock file's JSON all
parse.

Pre-existing lock drift left alone because it is unrelated to this migration:
the standalone lock still lists `flit.nvim`, `leap.nvim`, `mini.ai`,
`mini.comment`, `mini.move`, `mini.pairs`, `mini.surround`, `vim-repeat`
and `yanky.nvim`, which `lua/plugins.lua` does not declare (some are declared
only by the VS Code profile, others are transitive dependencies or history).
No user Neovim state was touched; the navigator installs on the next normal
start.

## Checks run

| Check | Result |
|---|---|
| `05-validate.sh` (03 + 04 + final-state) | 36 passed, 0 failed, 0 skipped; exit 0 |
| `bash -n scripts/tuios-wt.sh`, `bash -n 05-validate.sh` | pass |
| `zsh -n .zshenv`, `zsh -n .zshrc` | pass |
| `ruby -ryaml -e 'YAML.load_file("install.conf.yaml")'` | pass |
| TOML through TUIOS (`get-config`, `config origin`, `config apply`) | pass |
| `nvim --headless -u NONE` load of `init.lua` and `tuios-session.lua` | pass |
| `git grep` for zellij/worktrunk outside historical ADRs and `.scratch` | clean (preset name only) |

## Authorized machine steps (after the commits)

1. `./install --only link` (from this worktree) ran after all commits. It
   initialised the `dotbot` submodule, relinked the managed `.config`
   directories and `.zshenv`/`.zshrc`/`.ignore`, created
   `~/.config/tuios/config.d/10-dotfiles.toml` and `~/.local/bin/tuios-wt`,
   and left the existing `.config/tuios/config.toml` (5915 bytes, only
   `[startup] tiled/daemon`, no conflicting keys) in place. The old
   `~/.config/zellij` and `~/.config/worktrunk` symlinks still point at the
   main checkout, whose files exist until this branch is integrated; Dotbot's
   clean step does not remove a non-broken link. **Follow-up:** re-run
   `./install --only link` from the integrated checkout after the merge so the
   links target the durable checkout rather than this worktree.
2. `brew uninstall zellij worktrunk` removed zellij 0.46.0 and worktrunk 0.82.0
   (exit 0); `command -v zellij` and `command -v wt` no longer resolve.

Before the uninstall, a running zellij session was detected:
`/usr/bin/login … /bin/zsh -c 'exec /opt/homebrew/bin/zellij'` (pid 598) and
`/opt/homebrew/bin/zellij` (pid 614). The running process was left alone and
survived the uninstall (its binary is unlinked); singletons/new windows use the
new Ghostty default only after Ghostty reloads or restarts.

## Skipped or not verified

- No real Ghostty UI observation (human step: restart Ghostty and confirm the
  TUIOS launch, terminal-mode start, theme, and Ctrl+g preset).
- No real `opencode` pane was started (shared machine state); the wrapper
  runs the same argv. No live `tuios fan` / `ship push` (agent
  harness/network), as in ticket 03.
- OpenCode conversation resume was not demonstrated end to end (needs the
  OpenCode integration installed and a hook-reported conversation id); the
  `ask` setting and its default are verified from the daemon.
- `nvim-pack-lock.json` was not updated: the real Neovim configuration was
  not started (explicitly out of scope). It gains the navigator entry on the
  user's next normal Neovim start.
- No bootstrap and no push.
