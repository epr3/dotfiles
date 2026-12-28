# 05: Align TDD and bug diagnosis

**Status:** ready-for-agent

## What to build

Refresh tdd and diagnosing-bugs so changes and diagnoses rely on observable behavior and independent evidence.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [ ] A mock that invents dependency behavior is checked against documentation, types, recorded responses or contract evidence.
- [ ] A sample failure follows the Upstream diagnosis loop through reproduction and verification while respecting repository testing policy.
- [ ] Interface questions load codebase-design as a reference without assuming a specific harness tool.

## Blocked by

None (can start immediately)
