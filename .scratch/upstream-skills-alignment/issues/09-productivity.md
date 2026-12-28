# 09: Align productivity skills

**Status:** done

## What to build

Refresh handoff, teach, to-questionnaire, wait-what and writing-for-agents so users can transfer, explain and clarify work using Upstream guidance.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] Handoffs include creation time and direct recipients to recheck branches, PRs and issues before relying on them.
- [x] Teaching cites only URLs opened in the current session.
- [x] Walk through a questionnaire, clarification and agent-writing request; each follows its refreshed guidance and resolves supporting references.

## Blocked by

None (can start immediately)

## Comments

Implemented on `upstream-skills-alignment` in `c0d6a64` (`docs(skills): align productivity skills with upstream`). Refreshed `handoff` (document starts with date/time; tells the next agent to recheck branches, PRs and issues before acting) and `teach` (cite only URLs opened this session; removed orphaned `teach/GLOSSARY-FORMAT.md`; aligned learning-record guidance). `to-questionnaire`, `wait-what` and `writing-for-agents` were already byte-identical to Upstream `a4351dd7ce7ab86cc94a183efb05abaccbae2470`. Checks: full Upstream diff, frontmatter byte-identity, teach links resolve, no dangling references after removal. Code review: no remaining findings. No maintained suite; no write scenario changed.
