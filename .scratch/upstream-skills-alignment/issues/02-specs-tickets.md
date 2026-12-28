# 02: Align specification and ticket creation

**Status:** ready-for-agent

## What to build

Refresh to-spec, to-tickets and triage so plans become tracker-compatible specs and dependency-ordered tickets.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [ ] Spec and ticket destinations follow local board resolution, not hard-coded Upstream locations.
- [ ] The Upstream per-ticket template is the default; explicit tracker format, numbering and metadata override it.
- [ ] Local tickets preserve blockers and one item per ticket; real trackers use native blocking links where available. Triage roles apply only when enabled.

## Blocked by

None (can start immediately)
