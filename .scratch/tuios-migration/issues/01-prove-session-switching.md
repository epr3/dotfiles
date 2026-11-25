# 01: Prove safe Worktrunk session switching

**Status:** ready-for-agent

## What to build

Demonstrate that a Worktrunk switch can safely create or reuse the correct TUIOS multiplexer session and target the intended attached client, without disturbing existing terminal sessions. This is a feasibility prototype, not a default switch.

## Acceptance criteria

- [ ] Verify daemon isolation before disruptive operations and exercise the flow with temporary sessions.
- [ ] Demonstrate create and reuse from the Worktrunk hook, including correct client targeting with multiple clients and actionable failures when targeting is unsafe.
- [ ] Demonstrate collision-resistant repository-and-branch identity, including same-named repositories, identical branches and collision-prone names.
- [ ] Verify new-session detection, worktree cwd and layout initialization are feasible without modifying an existing session.
- [ ] Record findings and consult the user if a material requirement cannot be met reliably; retain Zellij.

## Blocked by

- None (can start immediately)
