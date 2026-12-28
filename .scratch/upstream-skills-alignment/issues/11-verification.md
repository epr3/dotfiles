# 11: Verify complete alignment and update provenance

**Status:** done

## What to build

Reconcile the derived-skill inventory with the completed refresh and record the source revision in existing credits.

Use Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] Account for renamed and customized counterparts across engineering and productivity, including supporting documents and attribution. Flag any uncovered behavior or dangling references.
- [x] Check shared entry points and cross-skill calls in Pi and OpenCode, including context resolution and the distinct standalone and autonomous authorization boundaries.
- [x] Verify unchanged frontmatter, executable scripts, unrelated skills and existing ADRs; no new standalone skills, maintained suite or synchronization machinery.
- [x] Credits identify a4351dd7ce7ab86cc94a183efb05abaccbae2470 as one-off provenance, not a runtime dependency. Report checks performed and any gaps.

## Blocked by

- [01: Align domain modeling and grilling](01-domain-grilling.md)
- [02: Align specification and ticket creation](02-specs-tickets.md)
- [03: Align research and wayfinding](03-research-wayfinding.md)
- [04: Align architecture and prototyping](04-architecture-prototypes.md)
- [07: Align standalone implementation](07-standalone.md)
- [08: Align autonomous specification implementation](08-autonomous.md)
- [09: Align productivity skills](09-productivity.md)
- [10: Align engineering communication skills](10-communication.md)

## Comments

Implemented on `upstream-skills-alignment` in `69280a4` (`docs(skills): align setup-context and record upstream provenance`). Refreshed the renamed `setup-context` counterpart of Upstream `setup-matt-pocock-skills` at `a4351dd7ce7ab86cc94a183efb05abaccbae2470` (legacy `CONTEXT.md`/`CONTEXT-MAP.md` migration offer, bounded-context guidance, PR/MR request-surface wording, GitHub/GitLab reachability, GitLab MR summary, seed tracker command/heading refreshes) while preserving the local context store, in-repo/worktree resolution, per-class artifact locations, glossary maps, tracker configuration and byte-identical scripts. Updated `.config/opencode/CREDITS.md` to revision `a4351dd7ce7ab86cc94a183efb05abaccbae2470`, December 2026, as provenance not a maintained pin; `skills/pr/CREDITS.md` attribution preserved. Verification performed: derived-skill inventory compared to Upstream including renamed counterpart; local-only skills unchanged; frontmatter byte-identical across skills vs `main`; scripts and existing ADRs unchanged; no new skills, maintained suite or sync machinery; `~/.agents/skills` symlink points at the repo `skills/`; no stale `setup-matt-pocock-skills`/`Skill tool` wording; 65 relative links checked with none broken; `resolve-location.sh` verified in-repo and in a disposable context-repo; standalone vs autonomous authorization boundaries verified. Gaps: no live Pi/OpenCode invocation or install; `wizard/template.sh` upstream executable changes intentionally retained out of scope; contextual slash references remain for `/setup-context`, `/triage`, `/teach`, entry-point metadata and the GitLab `/blocked_by` quick action; no push. Code-review findings verified/fixed in `f76ed9a`/`d436eaa`; no remaining findings.
