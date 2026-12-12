# 02: Replace plan with planner

**Status:** ready-for-agent

## Parent

`../spec.md`

## What to build

Replace OpenCode's built-in planning agent with an explicit `planner` agent in the tracked global OpenCode configuration. The built-in `plan` agent is disabled, `planner` carries an explicit prompt and explicit ordered permissions written from the documented planning role and the intent already expressed in the tracked configuration, and the model previously assigned to `plan` is carried over. The planner retains narrowly scoped permission to write documentation and context artifacts (board items, documentation, and glossary files, including the currently intended allowance), remains unable to make implementation edits, and remains unable to launch the implementer and merger subagents. Unrelated configuration and unrelated working-tree changes are preserved. The replacement is ready for the user to test in a live session; no automated checks are run for this ticket.

## Acceptance criteria

- [ ] The built-in `plan` agent is disabled and no longer usable.
- [ ] `planner` is defined under its distinct ID with an explicit, inspectable prompt preserving the planning role's established behavior.
- [ ] `planner` uses the model previously assigned to `plan`.
- [ ] `planner` retains the narrow documentation/context edit allowance, including the currently intended scope, and no broader edit access.
- [ ] `planner` cannot launch the implementer or merger subagents.
- [ ] References to the retired `plan` ID in the configuration are migrated; ordinary-word mentions of "plan" elsewhere are untouched.
- [ ] Other agents (including `general`, `explore`, the internal maintenance agents, and the custom subagents) and unrelated configuration are unchanged.
- [ ] The change is handed off for the user to verify in a live session (selectability, an allowed documentation write where the runtime permits, and a denied implementation edit); no automated verification is claimed.

## Blocked by

None (can start immediately).
