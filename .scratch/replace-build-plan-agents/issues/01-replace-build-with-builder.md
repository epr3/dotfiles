# 01: Replace build with builder

**Status:** ready-for-agent

## Parent

`../spec.md`

## What to build

Replace OpenCode's built-in implementing agent with an explicit `builder` agent in the tracked global OpenCode configuration. The built-in `build` agent is disabled, `builder` carries an explicit prompt and explicit ordered permissions written from the documented implementing role and the intent already expressed in the tracked configuration, the model previously assigned to `build` is carried over, and `builder` becomes the default agent. Unrelated configuration and unrelated working-tree changes are preserved. The replacement is ready for the user to test in a live session; no automated checks are run for this ticket.

## Acceptance criteria

- [ ] The built-in `build` agent is disabled and no longer usable.
- [ ] `builder` is defined under its distinct ID with an explicit, inspectable prompt preserving the implementing role's established behavior.
- [ ] `builder` has explicit permissions preserving broad execution access, with no reliance on inherited defaults.
- [ ] `builder` uses the model previously assigned to `build`.
- [ ] `builder` is the default agent, so new sessions start in the implementing role.
- [ ] References to the retired `build` ID in the configuration are migrated; ordinary-word mentions of "build" elsewhere are untouched.
- [ ] Other agents (including `general`, `explore`, the internal maintenance agents, and the custom subagents) and unrelated configuration are unchanged.
- [ ] The change is handed off for the user to verify in a live session (default agent, selectability, and observed behavior); no automated verification is claimed.

## Blocked by

None (can start immediately).
