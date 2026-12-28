# Align shared skills with Upstream

## Problem Statement

Our shared skills have drifted from Upstream. We miss useful guidance, and duplicated instructions make it hard to distinguish deliberate adaptations from stale wording. Replacing the skills wholesale would break local context resolution and change when agents can modify work or commit it.

## Solution

Refresh existing Upstream-derived skills once, using Upstream wording, structure and behavior by default. Keep the same entry points in Pi and OpenCode. Let standalone implementation stop for user decisions after review, while Implement-spec continues to integrate tickets autonomously with a choice of history styles.

## User Stories

1. As a maintainer, I want renamed and customized skills included so that name differences do not hide drift.
2. As a maintainer, I want supporting guidance refreshed alongside entry points so that instructions agree.
3. As a maintainer, I want the source revision recorded so that I can trace the refresh without maintaining a sync process.
4. As a Pi or OpenCode user, I want existing triggers and cross-skill calls to work so that I can keep my workflow.
5. As a contributor, I want each artifact sent to its configured destination so that context stays on the correct branch.
6. As a domain expert, I want ambiguous terms qualified so that readers can distinguish concepts within a context.
7. As an author, I want date-prefixed ADRs so that parallel work does not require sequence allocation.
8. As a planning partner, I want unresolved facts checked before an interview ends so that decisions rest on evidence.
9. As a recipient, I want dated handoffs and a reminder to recheck live state so that I do not act on stale information.
10. As a learner, I want citations verified in the session so that I can follow the sources.
11. As a planner, I want research to block dependent discussions so that findings arrive before decisions.
12. As a planner, I want remaining unspecified work surfaced when the frontier empties so that scope is not silently dropped.
13. As a ticket author, I want a complete default template that yields to tracker rules so that tickets are usable wherever published.
14. As a designer, I want the relevant prototype guide loaded so that I get a usable logic demo or comparable UI variants.
15. As a developer, I want test-first guidance before behavior changes so that tests capture the intended contract.
16. As a developer, I want mocks grounded in independent evidence so that tests cannot pass against invented behavior.
17. As a reviewer, I want uncommitted and new files included so that a work-in-progress review covers the actual change.
18. As a standalone user, I want review findings before fixes or commits so that I can decide what happens next.
19. As a spec owner, I want independent tickets implemented concurrently so that integration does not stall unrelated work.
20. As a maintainer, I want merge boundaries by default so that I can identify and revert a ticket.
21. As a maintainer, I want to request linear history in ordinary language so that I can avoid merge commits without learning flags.
22. As a spec owner, I want ambiguous conflicts escalated so that automation does not silently choose product behavior.
23. As a spec owner, I want final review corrections committed autonomously so that the completed integration includes the fixes.

## Implementation Decisions

- Compare every existing derived skill, including renamed variants, against [Upstream at a4351dd7ce7ab86cc94a183efb05abaccbae2470](https://github.com/mattpocock/skills/tree/a4351dd7ce7ab86cc94a183efb05abaccbae2470). Match by purpose and provenance across engineering and productivity. Refresh descriptions in the body, examples, templates and reference prose. Follow Upstream organization and wording verbatim where compatible, including new guidance. Keep necessary adaptations inline. Maintain working references after reorganizing documents.
- Preserve local frontmatter, skill names, executable scripts and harness-neutral loading. Record the revision in existing credits as provenance, not a dependency. Preserve per-skill attribution.
- Keep setup-context, the Agent context store, in-repo and worktree resolution, per-class Artifact locations, glossary maps and tracker configuration. Keep date-prefixed ADR names without sequence allocation. Adopt the remaining Upstream domain guidance, including qualified generic nouns.
- Require factual closure in grilling, timestamps and live-state rechecks in handoffs, and only URLs opened this session as teaching citations. In wayfinder, research blocks the discussion that needs it; ask how to ticket remaining unspecified scope when the frontier empties. Retain configured claiming and blocking conventions.
- Use the Upstream per-ticket template by default. Explicit tracker format, numbering and metadata win. Resolve the board independently of the template. Preserve dependency order, one item per ticket, native blocking links where available and conditional triage.
- Delegate prototype details to the appropriate guide. Retain single-file interactive logic walkthroughs with free play and same-route UI variants with a shareable selector and floating switcher.
- Invoke TDD before behavior changes, respecting repository testing policies. Check boundary mock behavior against independent evidence such as contracts, documentation or recorded responses.
- Review from the fixed point's merge base through the working tree, including committed, staged, unstaged and non-ignored untracked content unless explicitly narrowed. Validate the reference and combined scope before delegation; untracked-only work is not empty. Give both parallel Standards and Spec reviewers the same scope and commit list. Report both results.
- Standalone implement implements, reviews, reports and stops. Fixing review findings and committing each require their own explicit authorization; neither implies the other. Existing Git permissions still apply.
- Implement-spec remains autonomous. Isolated implementers commit ticket work and report readiness without merging the integration tip themselves. Keep dependency-aware concurrent scheduling. Delegate final reconciliation and integration to a merger, one ticket at a time against the latest integration tip.
- Select the session strategy from natural-language intent, then repository conventions, then explicit merge commits by default. Stop on conflict with mandatory repository policy. Pass the strategy in delegation instructions only; introduce no CLI flags or global merger changes.
- In merge mode reconcile the latest integration tip into the ticket as needed, then create an explicit integration merge commit even when fast-forward is possible. In linear mode rebase ticket work onto the latest integration tip and fast-forward only. If the tip advances, reconcile again. Never silently change strategy, discard work or rewrite shared integration history.
- Resolve and report unambiguous conflicts; pause on ambiguous ones. After all tickets integrate, review the integration branch. A fresh implementer fixes findings and commits corrections directly there without another ticket or merge boundary. Preserve existing completion and publication rules; no new push authorization.

## Testing Decisions

Use one existing seam: the shared skill as invoked by a user in Pi or OpenCode. Check resulting artifacts, decisions, permissions and Git history rather than matching prose. Follow the repository ADR on targeted ad hoc checks instead of adding a maintained suite. Use disposable work for scenarios involving writes.

- Compare the derived-skill inventory and supporting documents to the recorded revision. Check attribution, intact metadata and scripts, reachable references and equivalent cross-skill loading across harnesses.
- Exercise domain modeling and ticket publication with in-repo and branch-aware context, a relocated board, a custom tracker template and disabled triage. Check date-based ADRs, qualified terms, default templates and explicit overrides.
- Walk through unresolved facts, stale handoff state, unopened citations, blocked discussions, an empty frontier with unspecified scope, both prototype branches and a drifting boundary mock. Check the user-visible outcomes above.
- Review a mixed checkout, an untracked-only checkout, an ignored file, an invalid reference, an empty comparison and an explicitly narrowed scope. Verify both reviewers see the intended changes.
- Exercise standalone implementation with findings, then separate fixes-only and commit-only requests. Confirm the default stop, independent permissions, TDD ordering and respect for a repository without a maintained suite.
- Simulate two tickets finishing from the same base under each strategy. Inspect history for preserved work, one explicit merge per ticket by default or linear fast-forwards on request. Check repository defaults, policy conflicts, a moving integration tip, clear and ambiguous conflicts, and direct final-review fixes. Confirm unrelated merger behavior is unchanged.

## Out of Scope

New standalone Upstream skills, unrelated local skills, executable changes, frontmatter changes, automated synchronization, rewriting existing ADRs, new integration flags, global merger defaults and a maintained test suite.

## Further Notes

This is a one-off alignment. The local exceptions above take precedence over conflicting Upstream instructions. The local board uses Markdown and no triage labels.
