# 02: Replace plan with planner

**Status:** done

## Parent

`../spec.md`

## What to build

Replace OpenCode's built-in planning agent with an explicit `planner` agent in the tracked global OpenCode configuration. The built-in `plan` agent is disabled, `planner` carries an explicit prompt and explicit ordered permissions written from the documented planning role and the intent already expressed in the tracked configuration, and the model previously assigned to `plan` is carried over. The planner retains narrowly scoped permission to write documentation and context artifacts (board items, documentation, and glossary files, including the currently intended allowance), remains unable to make implementation edits, and remains unable to launch the implementer and merger subagents. Unrelated configuration and unrelated working-tree changes are preserved. The replacement is ready for the user to test in a live session; no automated checks are run for this ticket.

## Acceptance criteria

- [x] The built-in `plan` agent is disabled and no longer usable.
- [x] `planner` is defined under its distinct ID with an explicit, inspectable prompt preserving the planning role's established behavior.
- [x] `planner` uses the model previously assigned to `plan`.
- [x] `planner` retains the narrow documentation/context edit allowance, including the currently intended scope, and no broader edit access.
- [x] `planner` cannot launch the implementer or merger subagents.
- [x] References to the retired `plan` ID in the configuration are migrated; ordinary-word mentions of "plan" elsewhere are untouched.
- [x] Other agents (including `general`, `explore`, the internal maintenance agents, and the custom subagents) and unrelated configuration are unchanged.
- [x] The change is handed off for the user to verify in a live session (selectability, an allowed documentation write where the runtime permits, and a denied implementation edit); no automated verification is claimed.

## Blocked by

None (can start immediately).

## Comments

Implemented on integration branch `replace-build-plan-agents` (linear, no merge commits): `594abda` (seed: pre-existing working-tree widening of the plan edit allowance — `docs/agents/**` -> `docs/**` plus glossary globs — preserved verbatim per spec stories 11/21 and ticket 02's "currently intended scope") + `8965d12` (spec/tickets) + `5b12391` (ticket 01) + `9c3a03b` (this ticket, cherry-picked by the merger; no conflicts) + `0a64c9a` (code-review fixes). This ticket changed only the plan block in `.config/opencode/opencode.json` (plan disabled via V2 `disabled: true`, explicit planner with carried-over model, edit deny-then-allowlist ordering, implementer/merger launch denials last).

Code review: Standards no hard violations; Spec 1 major (permissions still relied on inherited defaults for working actions) + 1 minor (limitation stated only in planner's prompt) — both fixed in `0a64c9a` (explicit ordered permissions for both replacements, planner's broad subagent allow ordered before its two denials; limitation bullet added to builder's prompt; status-log entry in `docs/opencode-v2-status.md`). The widened `docs/**`/glossary allowance flagged as scope tension is the seeded user WIP above, retained deliberately per spec. Verification was JSON parse/diff review per spec Testing Decisions; live-session behavior (selectability, an allowed documentation write where the runtime permits, denied implementation edit and implementer/merger launches) is manual by the user and pending — not claimed verified. Limitation: explicit definitions govern only the owned prompt/permission layers; provider/runtime restrictions outside the definition may still apply.

Fast-forward merged into `main` after this commit; integration and ticket branches deleted; not pushed.
