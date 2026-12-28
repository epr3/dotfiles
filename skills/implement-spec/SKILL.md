---
name: implement-spec
description: "Implement the result of /to-spec and /to-tickets in code."
disable-model-invocation: true
---

You have been provided a spec. This spec should have tickets associated with it, describing how to implement the spec.

The issue tracker should have been provided to you. If not, tell the user to run `/setup-context`.

The goal is the entire spec implemented on a single **integration branch**, with every ticket resolved the way the issue tracker closes work.

The tickets are not a list of steps. They are a **task graph** with blocking relationships between them. This means there is always a **frontier** of tickets which are ready to be grabbed.

Delegate all hands-on work, including debugging, to subagents, each started with a fresh context window.

Communication to and from subagents should be sparse. Communicate primarily through **context pointers**: to the spec, tickets, research notes, and previous commits. Don't duplicate information already available via pointers.

**Implementer subagents** should be run in the background where possible for maximum concurrency.

## History strategy

Select the session's **history strategy** from, in order:

1. Natural-language user intent (for example, "no merge commits" for **linear mode**).
2. Repository conventions.
3. Explicit merge commits by default (**merge mode**).

If the choice conflicts with mandatory repository policy, stop execution and tell the user.

- **Merge mode**: reconcile the latest integration tip into the ticket as needed, then create an explicit integration merge commit even when fast-forward is possible.
- **Linear mode**: rebase ticket work onto the latest integration tip and fast-forward only.

If the integration tip advances, reconcile again. Never silently change strategy, discard work, or rewrite shared integration history.

Pass the selected strategy and its mode mechanics and rules (the reconcile step and merge-commit vs rebase/fast-forward requirement above, plus re-reconciling when the tip advances) in the delegation instructions to the **merger subagent** only. Do not add CLI flags or change global merger defaults.

## Steps

1. Read the spec and tickets to understand the task graph.

2. (optional) Use an **exploration subagent** to conduct any exploration required by the tickets - relevant codebase files or external documentation. Ensure the exploration subagent can save files - it should save its markdown notes in a directory outside the repo, accessible by all future subagents. This lets **implementer subagents** focus on implementation rather than exploration.

3. Create the integration branch. If the issue tracker closes work through PRs, or the user asks for one, open a draft PR after the first integration in step 5 (a branch with no commits ahead of main can't open one), marked as closing the spec and tickets.

4. Use a fresh **implementer subagent** for each ticket, each in its own worktree on its own branch. Each implementer subagent:
   - confirms its worktree is based on the integration branch before starting, and resets onto it if not;
   - loads the skill named "tdd" to build the ticket;
   - commits the ticket's work as needed, then reports readiness without merging or reconciling the integration branch tip itself

5. Once an **implementer subagent** reports readiness, integrate the ticket onto the integration branch with a **merger subagent**, one ticket at a time against the latest integration tip. Tell the merger the selected **history strategy** and its mode mechanics and rules (from *History strategy*: how to reconcile, the explicit merge commit / fast-forward-only requirement, and the re-reconcile rule); the merger alone reconciles and retries against a moving tip. The merger:
   - reconciles the latest integration tip into the ticket and integrates it per the selected strategy;
   - resolves unambiguous conflicts and reports them;
   - pauses and asks the user for input on ambiguous conflicts.

6. If this changes the **frontier** of available tickets, kick off more **implementer subagents** to work on the new tickets. This allows for maximum concurrency.

7. Once all tickets are complete, load the skill named "code-review" to review the work on the integration branch. Fix all issues raised by the code review in a single fresh **implementer subagent**, committing the corrections directly on the integration branch without another ticket or merge boundary.

8. If a draft PR exists, rewrite its body (keeping the closing references), comment the code review's reports on it and mark it ready for review. Otherwise (the local-markdown tracker has no PRs), resolve each ticket the way the issue tracker closes work, and report the integration branch.

9. Clean up all **implementer subagent** worktrees.
