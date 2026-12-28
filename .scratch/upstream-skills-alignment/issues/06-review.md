# 06: Expand code review coverage

**Status:** ready-for-agent

## What to build

Refresh code-review so both parallel reviewers inspect the same requested changes and report Standards and Spec findings side by side.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [ ] Default coverage spans the fixed point’s merge base through committed, staged and unstaged work plus non-ignored untracked content. Explicit narrower scope wins.
- [ ] Invalid references and genuinely empty comparisons stop before delegation; untracked-only work is reviewable.
- [ ] Both reviewers receive the same scope and commit list; spec lookup honors the configured tracker.

## Blocked by

None (can start immediately)
