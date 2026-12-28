# 05: Align TDD and bug diagnosis

**Status:** done

## What to build

Refresh tdd and diagnosing-bugs so changes and diagnoses rely on observable behavior and independent evidence.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] A mock that invents dependency behavior is checked against documentation, types, recorded responses or contract evidence.
- [x] A sample failure follows the Upstream diagnosis loop through reproduction and verification while respecting repository testing policy.
- [x] Interface questions load codebase-design as a reference without assuming a specific harness tool.

## Blocked by

None (can start immediately)

## Comments

Implemented on `upstream-skills-alignment` in `a6d0b2e` (`docs(skills): add mock drift anti-pattern to tdd`). Added the Upstream **Mock drift** anti-pattern with independent evidence (recorded response, dependency docs/types, contract test) to `tdd`; kept `codebase-design` loading harness-neutral; aligned `diagnosing-bugs` while preserving local glossary/ADR artifact resolution; review added the repository-testing-policy qualifier to the diagnosis regression-test loop. `tdd/mocking.md`, `tdd/tests.md` and `diagnosing-bugs/scripts/hitl-loop.template.sh` are byte-identical to prior/Upstream. Checks: per-file Upstream diff, frontmatter and script hashes, reference reachability, disposable temp-dir red→fix→green repro outside the repo. Code-review finding (testing policy qualifier) fixed in `f76ed9a`/`d436eaa`; no remaining findings. No maintained suite.
