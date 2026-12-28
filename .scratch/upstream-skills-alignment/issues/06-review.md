# 06: Expand code review coverage

**Status:** done

## What to build

Refresh code-review so both parallel reviewers inspect the same requested changes and report Standards and Spec findings side by side.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] Default coverage spans the fixed point’s merge base through committed, staged and unstaged work plus non-ignored untracked content. Explicit narrower scope wins.
- [x] Invalid references and genuinely empty comparisons stop before delegation; untracked-only work is reviewable.
- [x] Both reviewers receive the same scope and commit list; spec lookup honors the configured tracker.

## Blocked by

None (can start immediately)

## Comments

Implemented on `upstream-skills-alignment` in `a93a3f3` (`docs(skills): align code review with upstream coverage`). Refreshed `code-review` to Upstream `a4351dd7ce7ab86cc94a183efb05abaccbae2470`: default scope runs from the fixed point's merge base through committed, staged and unstaged changes plus non-ignored untracked files; validates the fixed point and combined scope before delegation; untracked-only work is reviewable; both Standards and Spec reviewers receive the same scope commands and commit list; spec lookup honors the configured tracker; word caps removed and smell baseline/reporting retained. Checks in disposable repos: mixed checkout, untracked-only, ignored-only, empty comparison, invalid ref, narrower path scope and commit list all passed; `git diff --check` clean; frontmatter unchanged. Code review: no remaining findings. No maintained suite.
