# 03: Align research and wayfinding

**Status:** done

## What to build

Refresh research and wayfinder so planning decisions wait for evidence and unfinished scope stays visible.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] Research notes use the configured Artifact location and retain source references.
- [x] A research ticket blocks the discussion that needs its results; configured claiming and blocking conventions remain intact.
- [x] An empty frontier with unspecified scope prompts the user about ticketing the remainder.

## Blocked by

None (can start immediately)

## Comments

Implemented on `upstream-skills-alignment` in `0a7737d` (`docs(skills): align wayfinder with upstream`). Aligned `wayfinder` to Upstream `a4351dd7ce7ab86cc94a183efb05abaccbae2470`: a research ticket always blocks a grilling ticket where its findings are discussed; an empty frontier prompts the user to ticket remaining **Not yet specified** scope; prototype tickets load the `prototype` skill; research subagents use fresh context; `## Decisions so far` semantics preserved. `research` already matched Upstream while keeping the local `research` artifact-location resolution and source citations. Local configured claiming and blocking conventions retained. Checks: 12/12 content/reference assertions, `git diff --check`, references and scripts exist. Code review: no remaining findings. No live tracker walkthrough (prose-only change); no maintained suite.
