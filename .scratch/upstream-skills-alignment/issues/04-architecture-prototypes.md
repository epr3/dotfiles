# 04: Align architecture and prototyping

**Status:** done

## What to build

Refresh codebase-design, improve-codebase-architecture and prototype so design decisions and demonstrations use consistent guidance.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [x] An architecture discussion uses the shared design vocabulary and Upstream guidance for identifying deeper modules.
- [x] The prototype entry point delegates to the appropriate guide without duplicating detailed requirements.
- [x] Logic demos offer single-file free play and guided walkthroughs; UI variants share a route, URL selector and floating switcher.

## Blocked by

None (can start immediately)

## Comments

Implemented on `upstream-skills-alignment` in `b10ac83` (`docs(skills): align architecture and prototype skills with upstream`). Refreshed `improve-codebase-architecture` (loads `domain-modeling` at the start of the grilling loop, refers to `codebase-design` by skill name, Mermaid strict security level) and `prototype` (entry point delegates to `LOGIC.md`/`UI.md` and requires reading the relevant guide before building). `codebase-design` and the prototype guides already matched Upstream `a4351dd7ce7ab86cc94a183efb05abaccbae2470` verbatim; local single-file logic/free-play and same-route UI variant guidance retained. Checks: Upstream diff, frontmatter byte-identity, relative-link targets, referenced skill names, grep for stale `/codebase-design`/`securityLevel`/`setup-matt-pocock-skills`. Code-review finding (`ADR-0007` example) fixed in `f76ed9a`/`d436eaa`; no remaining findings. No maintained suite; no write scenario changed.
