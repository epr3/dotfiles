# 10: Align engineering communication skills

**Status:** done

## What to build

Refresh pr, retro and wizard so users can prepare PR descriptions, reflect on work and guide human-only steps using Upstream guidance.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] Walk through a sample change and confirm the PR description and retrospective each follow their respective Upstream structure and guidance.
- [x] A wizard request distinguishes human-only steps from agent-executable work and keeps existing scripts intact.

## Blocked by

None (can start immediately)

## Comments

Implemented on `upstream-skills-alignment` in `8812313` (`docs(skills): align communication skills with upstream`). Refreshed `retro` style-guide scope wording while keeping harness-neutral loading. `pr` and `wizard` skill bodies were already aligned with Upstream `a4351dd7ce7ab86cc94a183efb05abaccbae2470`; `pr` retains local glossary artifact location and `skills/pr/CREDITS.md` attribution; `wizard` retains human-only/agent-executable distinction and leaves `template.sh` unchanged (byte-identical, `bash -n` passed; Upstream executable changes are out of scope). Checks: Upstream diff, frontmatter byte-identity, references, disposable sample PR/retro walkthrough. Code review: no remaining findings. No maintained suite.
