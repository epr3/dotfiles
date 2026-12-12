# 01: Replace build with builder

**Status:** done

## Parent

`../spec.md`

## What to build

Replace OpenCode's built-in implementing agent with an explicit `builder` agent in the tracked global OpenCode configuration. The built-in `build` agent is disabled, `builder` carries an explicit prompt and explicit ordered permissions written from the documented implementing role and the intent already expressed in the tracked configuration, the model previously assigned to `build` is carried over, and `builder` becomes the default agent. Unrelated configuration and unrelated working-tree changes are preserved. The replacement is ready for the user to test in a live session; no automated checks are run for this ticket.

## Acceptance criteria

- [x] The built-in `build` agent is disabled and no longer usable.
- [x] `builder` is defined under its distinct ID with an explicit, inspectable prompt preserving the implementing role's established behavior.
- [x] `builder` has explicit permissions preserving broad execution access, with no reliance on inherited defaults.
- [x] `builder` uses the model previously assigned to `build`.
- [x] `builder` is the default agent, so new sessions start in the implementing role.
- [x] References to the retired `build` ID in the configuration are migrated; ordinary-word mentions of "build" elsewhere are untouched.
- [x] Other agents (including `general`, `explore`, the internal maintenance agents, and the custom subagents) and unrelated configuration are unchanged.
- [x] The change is handed off for the user to verify in a live session (default agent, selectability, and observed behavior); no automated verification is claimed.

## Blocked by

None (can start immediately).

## Comments

Implemented on integration branch `replace-build-plan-agents` (linear, no merge commits): `594abda` (seed: pre-existing working-tree widening of the plan edit allowance, preserved verbatim per spec story 21) + `8965d12` (spec/tickets) + `5b12391` (this ticket) + `9c3a03b` (ticket 02) + `0a64c9a` (code-review fixes). This ticket changed only `.config/opencode/opencode.json` (build disabled via V2 `disabled: true`, explicit builder with carried-over model, `default_agent: builder`) and `.opencode/commands/impeccable.md` (`agent: build` -> `builder`).

Code review: Standards no hard violations; Spec 1 major (builder/planner permissions still relied on inherited defaults for working actions) + 1 minor (limitation stated only in planner's prompt) — both fixed in `0a64c9a` (explicit ordered permissions for both replacements; limitation bullet added to builder's prompt; status-log entry in `docs/opencode-v2-status.md`). Verification was JSON parse/diff review per spec Testing Decisions; live-session behavior (default agent, selectability, disabled build) is manual by the user and pending — not claimed verified. Limitation: explicit definitions govern only the owned prompt/permission layers; provider/runtime restrictions outside the definition may still apply.

Fast-forward merged into `main` after this commit; integration and ticket branches deleted; not pushed.
