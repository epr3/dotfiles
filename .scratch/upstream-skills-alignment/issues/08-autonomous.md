# 08: Align autonomous specification implementation

**Status:** ready-for-agent

## What to build

Refresh implement-spec so isolated implementers complete tickets concurrently while the merger serializes integration against the latest tip.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [ ] Implementers use TDD, commit ticket work and report readiness without final reconciliation. The merger alone reconciles and retries against a moving tip.
- [ ] Natural-language choice precedes repository conventions, then explicit merge commits by default. Mandatory policy conflicts stop execution. No new flags or global merger changes.
- [ ] With two tickets from one base, merge mode produces an explicit merge per ticket; linear mode rebases and fast-forwards only. Preserve both changes without rewriting shared history or switching strategies.
- [ ] Clear conflicts are resolved and reported; ambiguous conflicts pause for input.
- [ ] After integration a fresh implementer fixes final review findings and commits directly to the integration branch. Existing completion rules and push permissions remain unchanged.

## Blocked by

- [05: Align TDD and bug diagnosis](05-tdd-diagnosis.md)
- [06: Expand code review coverage](06-review.md)
