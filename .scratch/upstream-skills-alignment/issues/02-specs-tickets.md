# 02: Align specification and ticket creation

**Status:** done

## What to build

Refresh to-spec, to-tickets and triage so plans become tracker-compatible specs and dependency-ordered tickets.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] Spec and ticket destinations follow local board resolution, not hard-coded Upstream locations.
- [x] The Upstream per-ticket template is the default; explicit tracker format, numbering and metadata override it.
- [x] Local tickets preserve blockers and one item per ticket; real trackers use native blocking links where available. Triage roles apply only when enabled.

## Blocked by

None (can start immediately)

## Comments

Implemented on `upstream-skills-alignment` in `8153fcd` (`docs(skills): align spec, tickets and triage with upstream`). Refreshed `to-spec`, `to-tickets` and `triage` to Upstream `a4351dd7ce7ab86cc94a183efb05abaccbae2470`: board location resolves per class via `resolve-location.sh board`; spec/ticket publication uses the configured tracker document; Upstream local and issue per-ticket templates are defaults while explicit tracker format, numbering and metadata win; dependency order, one item per ticket, native blocking links where available and conditional triage are preserved; local `/setup-context` and `<config-home>` references remain. Checks: Upstream diff, frontmatter byte-identity, relative-link checks, `resolve-location.sh board`. Review findings on template/status consistency fixed in `f76ed9a`/`d436eaa` (local board format is an explicit tracker override; Upstream default templates retained); no remaining findings. No maintained suite; no write scenario required script changes.
