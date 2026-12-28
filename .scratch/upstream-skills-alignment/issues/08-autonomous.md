# 08: Align autonomous specification implementation

**Status:** done

## What to build

Refresh implement-spec so isolated implementers complete tickets concurrently while the merger serializes integration against the latest tip.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] Implementers use TDD, commit ticket work and report readiness without final reconciliation. The merger alone reconciles and retries against a moving tip.
- [x] Natural-language choice precedes repository conventions, then explicit merge commits by default. Mandatory policy conflicts stop execution. No new flags or global merger changes.
- [x] With two tickets from one base, merge mode produces an explicit merge per ticket; linear mode rebases and fast-forwards only. Preserve both changes without rewriting shared history or switching strategies.
- [x] Clear conflicts are resolved and reported; ambiguous conflicts pause for input.
- [x] After integration a fresh implementer fixes final review findings and commits directly to the integration branch. Existing completion rules and push permissions remain unchanged.

## Blocked by

- [05: Align TDD and bug diagnosis](05-tdd-diagnosis.md)
- [06: Expand code review coverage](06-review.md)

## Comments

Implemented on `upstream-skills-alignment` in `c115a02` (`docs(skills): align implement-spec with upstream`). Refreshed `implement-spec` to Upstream `a4351dd7ce7ab86cc94a183efb05abaccbae2470` plus spec decisions: delegates all hands-on work/debugging to fresh subagents; implementers commit ticket work and report readiness without reconciling the integration tip; a merger reconciles/integrates one ticket at a time against the latest tip; history strategy is selected from natural-language intent, then repository conventions, then explicit merge commits, stops on mandatory policy conflict, and is passed only in delegation instructions; merge mode creates explicit per-ticket merge commits even when fast-forward is possible, linear mode rebases and fast-forwards only, re-reconciling a moving tip without switching strategy, discarding work or rewriting shared history; clear conflicts are reported and ambiguous ones pause; final code-review fixes by a fresh implementer commit directly on the integration branch; existing completion/publication rules and push permissions preserved. Checks: 28/28 disposable git-history simulations (both modes from one base, moving tip, clear/ambiguous conflicts, direct final fixes), `git diff --check`, frontmatter byte-identity. Gaps: no live harness run or draft-PR publication (local tracker has no PRs); no maintained suite. Code-review finding (pass mode mechanics, not just the strategy label) fixed in `f76ed9a`/`d436eaa`; no remaining findings.
