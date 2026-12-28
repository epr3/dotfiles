# 07: Align standalone implementation

**Status:** done

## What to build

Refresh implement so users see reviewed work before deciding whether to fix findings or commit.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] Behavior changes invoke TDD first subject to repository testing policy.
- [x] Completed work is reviewed including uncommitted changes. Findings are reported and the workflow stops without fixes or commits.
- [x] A fixes-only request does not commit; a commit-only request does not fix findings. Existing Git permissions remain in force.

## Blocked by

- [05: Align TDD and bug diagnosis](05-tdd-diagnosis.md)
- [06: Expand code review coverage](06-review.md)

## Comments

Implemented on `upstream-skills-alignment` in `6b5730e` (`docs(skills): align standalone implement with upstream`). Refreshed `implement` to fetch the ticket and its spec, state the title, load `tdd` before behaviour changes while respecting repository testing policy, review session work including uncommitted changes, report findings and stop; fixing findings and committing each require explicit authorization and neither implies the other; existing Git permissions remain; harness-neutral skill loading preserved. Checks: frontmatter byte-identity, referenced skills exist, harness-specific/automatic commit-or-fix wording absent, `git diff --check` clean. Gap: no live harness end-to-end walkthrough (prose-only verification); no maintained suite. Code review: no remaining findings.
