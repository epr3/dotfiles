# 11: Verify complete alignment and update provenance

**Status:** ready-for-agent

## What to build

Reconcile the derived-skill inventory with the completed refresh and record the source revision in existing credits.

Use Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [ ] Account for renamed and customized counterparts across engineering and productivity, including supporting documents and attribution. Flag any uncovered behavior or dangling references.
- [ ] Check shared entry points and cross-skill calls in Pi and OpenCode, including context resolution and the distinct standalone and autonomous authorization boundaries.
- [ ] Verify unchanged frontmatter, executable scripts, unrelated skills and existing ADRs; no new standalone skills, maintained suite or synchronization machinery.
- [ ] Credits identify a4351dd7ce7ab86cc94a183efb05abaccbae2470 as one-off provenance, not a runtime dependency. Report checks performed and any gaps.

## Blocked by

- [01: Align domain modeling and grilling](01-domain-grilling.md)
- [02: Align specification and ticket creation](02-specs-tickets.md)
- [03: Align research and wayfinding](03-research-wayfinding.md)
- [04: Align architecture and prototyping](04-architecture-prototypes.md)
- [07: Align standalone implementation](07-standalone.md)
- [08: Align autonomous specification implementation](08-autonomous.md)
- [09: Align productivity skills](09-productivity.md)
- [10: Align engineering communication skills](10-communication.md)
