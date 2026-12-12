# Spec: Replace OpenCode's built-in build and plan agents with explicit builder and planner agents

## Problem Statement

The two primary OpenCode agents I use every day — the implementing agent and the planning agent — come with prompts I cannot read and permission behavior I cannot fully predict. When a planning session refused to write a project artifact even though the tracked configuration appeared to allow that documentation write, I could not tell from the agent definition alone whether the refusal came from the inherited prompt, from permission rules, from repository instructions, or from a restriction enforced outside any agent definition. The goal is not a guarantee of unrestricted behavior; it is inspectable behavior for the layers I own.

## Solution

Disable OpenCode's built-in `build` and `plan` agents in favor of two new agents with distinct IDs, `builder` and `planner`, defined explicitly in the tracked global OpenCode configuration. `builder` becomes the default agent. Both replacements carry explicit, version-controlled prompts derived from the documented roles and from the intent already expressed in the tracked configuration, plus explicit ordered permissions. The planning role keeps its narrow documentation and context write permissions and its ban on launching implementation and integration subagents. Repository instructions continue to apply on top. Verification is manual: I will test the agents myself in a live session.

## User Stories

1. As an OpenCode user, I want the implementing and planning agents' prompts to be explicit text in my tracked configuration, so that I can read exactly what each agent is told to do.
2. As an OpenCode user, I want each replacement agent's permissions to be explicit ordered rules in my tracked configuration, so that I can predict which actions are allowed or denied without guessing at inherited defaults.
3. As an OpenCode user, I want the built-in `build` agent disabled rather than overridden in place, so that the replacement is unambiguous and cannot silently fall back to inherited behavior.
4. As an OpenCode user, I want the built-in `plan` agent disabled rather than overridden in place, so that the replacement is unambiguous and cannot silently fall back to inherited behavior.
5. As an OpenCode user, I want the replacements under distinct IDs (`builder` and `planner`), so that the agent picker and any reference to these agents name my definitions, not OpenCode's.
6. As an OpenCode user, I want `builder` to be the default agent, so that new sessions start with the implementing role as they did before.
7. As an OpenCode user, I want `builder` to preserve the implementing role's established behavior, so that existing workflows that rely on it keep working.
8. As an OpenCode user, I want `builder` to keep the model selection previously assigned to `build`, so that replacing the definition does not quietly change cost or quality characteristics.
9. As an OpenCode user, I want `planner` to preserve the planning role's established behavior, so that design discussion continues to work as before.
10. As an OpenCode user, I want `planner` to keep the model selection previously assigned to `plan`, so that replacing the definition does not quietly change cost or quality characteristics.
11. As an OpenCode user, I want `planner` to retain narrowly scoped permission to write documentation and context artifacts (board items, documentation, and glossary files), so that decisions reached during planning can be recorded where the runtime permits it.
12. As an OpenCode user, I want `planner` to remain unable to make implementation edits, so that the separation between planning and implementing stays enforced by configuration.
13. As an OpenCode user, I want `planner` to remain unable to launch the implementer and merger subagents, so that implementation and integration stay with the roles that own them.
14. As an OpenCode user, I want execution tools to remain available to both replacements, so that neither role loses the ability to run commands needed for its work.
15. As an OpenCode user, I want these definitions to live in the tracked global configuration, so that they apply across my OpenCode projects rather than in one repository.
16. As an OpenCode user, I want repository-level instructions to keep applying on top of the global definitions, so that per-repo rules still govern work in each repo.
17. As an OpenCode user, I want references to the retired `build` and `plan` IDs migrated to `builder` and `planner`, so that nothing in my configuration or plugins points at a disabled agent.
18. As an OpenCode user, I want the other configurable built-ins (`general` and `explore`) left untouched, so that this change stays scoped to the two agents I actually use as primary roles.
19. As an OpenCode user, I want the internal maintenance agents (compaction, title, summary) left untouched, so that session bookkeeping keeps working exactly as it does now.
20. As an OpenCode user, I want the existing custom subagents (implementer, tester, reviewer, merger, researcher) left untouched, so that delegated workflows are unaffected.
21. As an OpenCode user, I want unrelated existing configuration preserved, including unrelated working-tree changes to the planning permissions, so that replacing these agents does not clobber work in progress.
22. As a future maintainer, I want the limitation stated plainly — that explicit definitions cover only the layers I own and cannot remove restrictions enforced by the provider or runtime outside the agent definition — so that I do not mistake inspectability for a guarantee.
23. As an OpenCode user, I want to verify the replacements myself in a live session, so that behavior is judged from observed sessions rather than from a configuration that merely loads.

## Implementation Decisions

- Scope is exactly two agents: the built-in implementing agent and the built-in planning agent. No other built-in or custom agent is disabled, renamed, or redefined.
- Replace by disabling, not by overriding: each built-in is disabled and a new agent is defined under a distinct ID, so the replacements cannot inherit unseen prompt text or defaults.
- The implementing replacement becomes the default agent, preserving the previous session-start behavior.
- Both prompts are written explicitly from the documented V2 roles and from the intent already expressed in the tracked configuration (including the currently intended planning edit allowlist). Exact parity with unseen inherited prompts is neither possible nor required.
- Both permission sets are explicit and ordered, with the model selections previously assigned to the retired agents carried over to their replacements.
- The planning replacement keeps its narrow documentation/context edit allowance and its denials for launching the implementer and merger subagents, while implementation edits stay out of its role. The implementing replacement keeps broad execution permission.
- Definitions live in the tracked global OpenCode configuration so they apply across projects; repository instructions remain an additional, later layer and are not modified.
- References to the retired IDs are migrated as part of the change: the default-agent setting and the agent definitions themselves are the known references; plugins and other configuration are checked for further references before finishing. False-positive mentions of build/plan as ordinary words are not references and stay untouched.
- Unrelated configuration and unrelated working-tree changes are preserved.
- OpenCode V2 semantics relied on: `build`, `plan`, `general`, and `explore` are the configurable built-ins, overridable or disableable under the same configuration; `hidden` only affects listings and is not used as a restriction mechanism; `compaction`, `title`, and `summary` are internal and not selectable.
- Limitation to state in the change: an explicit agent definition governs only the prompt and permission layers the user owns. Restrictions enforced by the provider or runtime outside the agent definition may still apply and cannot be removed by this change.

## Testing Decisions

- Single seam, the highest available: a live OpenCode session. The behavior that matters is what the agent picker offers and what a running `builder`/`planner` session does, observed directly. No lower-level seam (parsing the configuration alone, or unit-testing individual rules) substitutes for that observation.
- Tests cover external behavior only: that `builder` is the default and both replacements are selectable, that `build` and `plan` no longer appear as usable agents, that `planner` can write an allowed documentation/context artifact where the runtime permits it, and that `planner` cannot make implementation edits or launch implementer/merger.
- No automated checks are run for this change and no test suite is added; the user tests the agents personally after the change. This matches the repo's established position of no maintained test suite for dotfiles configuration and the prior spec convention in this tracker of verifying the reader-visible result rather than adding automation.
- Prior art: earlier specs in this tracker verified the seam readers actually experience (rendered instructions, loaded configuration) instead of implementation details; this spec raises that seam to a live session because prompt and permission behavior only manifests there.

## Out of Scope

- Replacing, disabling, or redefining `general`, `explore`, or any internal maintenance agent.
- Changing the existing custom subagents or any repository-level instructions.
- Guaranteeing removal of restrictions enforced outside the agent definition (provider policy, runtime/plan-mode enforcement, or tool-layer limits). The change makes the owned layers inspectable; it does not promise unrestricted behavior.
- Automated verification: no test suite, CI check, or scripted assertion is added for agent behavior.
- Copying or approximating unseen inherited prompt text; the replacements' prompts are newly written from documented roles and tracked intent.

## Further Notes

- Origin: a grill-with-docs session. Settled decisions: inspectable behavior is the goal; existing roles and their explicit write boundaries are preserved; definitions apply globally with repository instructions still in effect; only `build` and `plan` are replaced; the planner keeps its narrow documentation/context write permissions; verification is manual by the user; replacements are named `builder` and `planner` with `builder` as default.
- Motivating incident: a planning session refused a project-artifact write that the tracked configuration appeared to allow, showing that config intent and session behavior must be checked in a live session, not inferred from the definition alone.
- Tracker: this repo uses local markdown under `.scratch/` with no label mechanism, so no triage label is applied to this spec.
