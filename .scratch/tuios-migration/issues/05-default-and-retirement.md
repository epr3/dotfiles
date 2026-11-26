# 05: Make TUIOS the default and retire Zellij

**Status:** done

## What to build

After required isolated validation, make TUIOS the terminal emulator's default multiplexer, retire Zellij-specific setup, and remove Worktrunk entirely, while retaining familiar workflows where practical.

## Acceptance criteria

- [x] Validate the complete Worktrunk-to-TUIOS workflow, recovery, correct client targeting, and session reuse in an isolated daemon without intentionally altering existing sessions.
- [x] Validate terminal-input startup, supported Catppuccin Macchiato styling and familiar key workflows; consult the user before removal if a material gap remains.
- [x] Only after required validation succeeds, switch the terminal emulator default; retire Zellij-specific configuration, integration and package declaration; and remove Worktrunk entirely (`.config/worktrunk`, the `.zshrc` integration line, its package declaration, active documentation references) per the 2026-11-25 user decision.
- [x] Update active documentation, glossary and package ownership information; preserve historical ADRs as historical records unless amendment or supersession is necessary.
- [x] Run targeted ad hoc configuration and syntax checks, report skipped or blocked checks, and do not run bootstrap or change home links without separate permission.

## Comments

- 2026-11-25 (user decision): remove Worktrunk entirely — its role is taken over by TUIOS's native worktree handling (see spec Amendments); the post-switch fetch and upstream rebase is dropped (TUIOS never fetches).
- 2026-11-25 (user decision): familiar-key validation must cover Alt+arrows moving through Neovim splits then TUIOS panes (tuios-nvim-navigator + `nvim_navigation = true`; see /private/var/folders/9m/gz359d257bzc6w13j1frt4q80000gn/T/opencode/tuios-migration-notes/neovim-nav-notes.md). Also decide at retirement whether the Ghostty alt+arrow CSI remaps and the Zellij Kitty-protocol workaround (both Zellij-specific) stay or go; look-sync.nvim is optional/cosmetic.
- 2026-11-26 (user decision): **accept the flagged Worktrunk gaps** (LLM commit messages, auto branch deletion, standalone squash/rebase, copy-ignored, for-each, prune, promote/relocate/tether) and proceed with removal.
- 2026-11-26 (user authorization): the agent MAY run `./install --only link` after its changes are committed, and MAY run `brew uninstall` for zellij and worktrunk at the very end. No full bootstrap, no push.
- 2026-11-26 (scope notes): also configure terminal-input startup (`startup.start_in_terminal_mode`), the built-in Catppuccin Macchiato theme, and the built-in Zellij keybinding preset where supported; switch the Ghostty `command` to TUIOS and decide the fate of the Ghostty alt+arrow CSI remaps; preserve historical ADRs, record the switch in a new dated ADR following docs/adr conventions.

- 2026-11-26 (code-review fix pass): fixed the review findings without behavior change — one atomic-publish helper in `tuios-session.lua`; `trim_dashes()` plus a `switch_or_attach()` rename in `scripts/tuios-wt.sh`; jq-based JSON reads (jq is a Brewfile dependency); the pack lock synced with `plugins.lua` (added `tuios-nvim-navigator`, dropped the obsoleted `vim-tmux-navigator`); README lists `tuios worktree diff`. Revalidated in an isolated daemon: 03 84/0/2, 04 74/0, `05-validate.sh` 36/0/0. Details in findings/05 "Code-review fixes".

## Blocked by

- [03: Add branch-oriented TUIOS sessions](03-branch-sessions.md)
- [04: Restore editing and agent context in TUIOS](04-restore-editing-context.md)

- 2026-11-26 (implementation summary): validated the production wiring in an isolated daemon (ticket 03 suite 84 pass/0 fail/2 skip; ticket 04 driver 74 pass/0 fail) before any default change; added terminal-input startup, Catppuccin Macchiato and the built-in Zellij keybinding preset to the managed fragment; switched Ghostty to launch TUIOS and kept the Alt+arrow CSI remaps (TUIOS terminal-mode pane focus and the Neovim navigator both need the real keys; `macos-option-as-alt` unchanged); retired Zellij and Worktrunk config, package entries, the Zellij Neovim module, the Worktrunk shell init, and active docs; added a dated ADR; recorded the combined `05-validate.sh` pass in findings/05-default-and-retirement.md. Authorized machine steps: `./install --only link` and `brew uninstall zellij worktrunk` were run after the commits. No bootstrap, no push, and the real Neovim config was not started (the navigator lock entry lands on the next normal `nvim` start).
