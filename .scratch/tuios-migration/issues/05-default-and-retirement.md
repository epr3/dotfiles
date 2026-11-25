# 05: Make TUIOS the default and retire Zellij

**Status:** ready-for-agent

## What to build

After required isolated validation, make TUIOS the terminal emulator's default multiplexer and retire Zellij-specific setup while retaining familiar workflows where practical.

## Acceptance criteria

- [ ] Validate the complete Worktrunk-to-TUIOS workflow, recovery, correct client targeting, and session reuse in an isolated daemon without intentionally altering existing sessions.
- [ ] Validate terminal-input startup, supported Catppuccin Macchiato styling and familiar key workflows; consult the user before removal if a material gap remains.
- [ ] Only after required validation succeeds, switch the terminal emulator default and retire Zellij-specific configuration, integration and package declaration; keep Worktrunk and its existing synchronization behavior.
- [ ] Update active documentation, glossary and package ownership information; preserve historical ADRs as historical records unless amendment or supersession is necessary.
- [ ] Run targeted ad hoc configuration and syntax checks, report skipped or blocked checks, and do not run bootstrap or change home links without separate permission.

## Blocked by

- [03: Add branch-oriented TUIOS sessions](03-branch-sessions.md)
- [04: Restore editing and agent context in TUIOS](04-restore-editing-context.md)
