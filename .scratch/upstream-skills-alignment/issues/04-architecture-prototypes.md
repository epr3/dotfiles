# 04: Align architecture and prototyping

**Status:** ready-for-agent

## What to build

Refresh codebase-design, improve-codebase-architecture and prototype so design decisions and demonstrations use consistent guidance.

Align wording, structure, behavior and supporting prose with Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470. Preserve the spec’s local exceptions, including setup-context, harness-neutral loading, frontmatter and scripts. Verify observable outcomes with targeted ad hoc checks.

## Acceptance criteria

- [ ] An architecture discussion uses the shared design vocabulary and Upstream guidance for identifying deeper modules.
- [ ] The prototype entry point delegates to the appropriate guide without duplicating detailed requirements.
- [ ] Logic demos offer single-file free play and guided walkthroughs; UI variants share a route, URL selector and floating switcher.

## Blocked by

None (can start immediately)
