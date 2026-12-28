# 01: Align domain modeling and grilling

**Status:** done

## What to build

Refresh domain-modeling, grilling, grill-me and grill-with-docs so interviews resolve facts and record precise terms in the correct context.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] An unresolved factual question prevents closure; decisions and final confirmation remain with the user.
- [x] Generic nouns are qualified within their context; glossary maps and both context storage modes still work.
- [x] ADR guidance uses the resolved destination and date-prefixed names without sequence allocation or renaming existing records.

## Blocked by

None (can start immediately)

## Comments

Implemented on `upstream-skills-alignment` in `27fc0a8` (`docs(skills): align domain modeling and grilling with upstream`). Aligned `domain-modeling` (`SKILL.md`, `ADR-FORMAT.md`, `GLOSSARY-FORMAT.md`), `grilling`, `grill-me` and `grill-with-docs` to Upstream `a4351dd7ce7ab86cc94a183efb05abaccbae2470`: factual closure and no premature exploration questions in `grilling`; qualified generic nouns, bold glossary cross-references and bounded-context link in domain modeling; ADR change lifecycle (new ADR records the dropped approach, old ADR deleted) while keeping date-prefixed names and resolved `adrs` destinations; `grill-me`/`grill-with-docs` already matched via harness-neutral loading. Frontmatter, context-store resolution, artifact locations and scripts unchanged. Checks: per-file Upstream diff, frontmatter byte-identity, relative-link resolution. Code-review findings (date-prefixed ADR examples, duplicate ADR lifecycle text, stale supersede wording in context skills) fixed in `f76ed9a`/`d436eaa`; no remaining findings. No maintained suite; no write scenario changed.
