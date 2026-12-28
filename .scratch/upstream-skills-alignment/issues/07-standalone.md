# 07: Align standalone implementation

**Status:** ready-for-agent

## What to build

Refresh implement so users see reviewed work before deciding whether to fix findings or commit.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [ ] Behavior changes invoke TDD first subject to repository testing policy.
- [ ] Completed work is reviewed including uncommitted changes. Findings are reported and the workflow stops without fixes or commits.
- [ ] A fixes-only request does not commit; a commit-only request does not fix findings. Existing Git permissions remain in force.

## Blocked by

- [05: Align TDD and bug diagnosis](05-tdd-diagnosis.md)
- [06: Expand code review coverage](06-review.md)
