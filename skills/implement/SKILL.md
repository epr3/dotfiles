---
name: implement
description: "Implement a piece of work based on a spec or set of tickets."
disable-model-invocation: true
---

Implement the work described by the user in the spec or tickets.

If the user passes a ticket reference, fetch it (and its spec, if any) from the configured issue tracker and state its title before starting. If the reference is ambiguous, ask. The issue tracker should have been provided to you. If not, tell the user to run `/setup-context`.

Before you change behaviour, load the skill named "tdd", respecting the repository's testing policy.

Run typechecking regularly, single test files regularly, and the full test suite once at the end, respecting the repository's testing policy.

Once done, load the skill named "code-review" to review the session's work, including uncommitted changes. Report the findings and stop; do not fix findings or commit by default.

Fixing review findings and committing each require their own explicit user authorization; neither implies the other. When the user authorizes a commit, commit the work to the current branch. Existing Git permissions still apply.
