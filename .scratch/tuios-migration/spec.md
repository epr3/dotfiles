# Replace Zellij with TUIOS

## Problem Statement

I want TUIOS to be my default terminal multiplexer without losing the branch-oriented workflow and recovery behavior I rely on today. A straightforward replacement would lose Zellij's per-pane Neovim resurrection and could disrupt Worktrunk's existing worktree automation or reuse the wrong project's session.

## Solution

Make TUIOS the default multiplexer hosted by the terminal emulator, preserving familiar workflows where practical. Remove Worktrunk and adopt TUIOS's native worktree handling, preserving the sibling worktree convention via its `[worktree] path` template. New sessions receive the existing OpenCode, lazygit, and shell layout; existing sessions remain untouched.

Demonstrate session switching and automatic per-pane Neovim recovery in an isolated daemon before changing the default or removing Zellij setup. If a material requirement cannot be met reliably, stop and consult the user rather than silently accepting a regression.

## User Stories

1. As a developer, I want TUIOS to open by default in my terminal emulator, so that I use one consistent multiplexer.
2. As a developer, I want familiar multiplexer workflows and keybindings preserved where practical, so that migration does not unnecessarily interrupt my habits.
3. As a developer, I want any material workflow that cannot be reproduced called out before Zellij is removed, so that I can decide whether to accept the gap.
4. As a developer, I want terminal input ready immediately where supported, so that I can type without changing modes first.
5. As a developer, I want Catppuccin Macchiato styling where supported, so that the new environment retains a familiar appearance.
6. As a developer, I want minor cosmetic differences to be acceptable, so that appearance does not block a functional migration.
7. As a developer, I want Worktrunk removed and its role taken over by TUIOS's native worktree handling, so that worktrees and sessions come from one tool.
8. As a developer, I want my sibling worktree directory convention preserved, so that worktrees remain where I expect them.
9. As a developer, I want new worktree branches created from an explicit base with TUIOS's model, accepting that automatic upstream setup is gone.
10. As a developer, I accept that the automatic fetch and upstream rebase on switch is dropped in favor of TUIOS's model (it never fetches), so that I run synchronization myself when wanted.
11. As a developer, I want switch, list, merge, and removal workflows available through TUIOS-native commands (`worktree new`, session switching, `worktree ls` with the MERGED column, `ship`/`fan keep --merge`, `worktree rm`), so that I can manage worktrees as before; any workflow without a credible equivalent is surfaced for my decision.
12. As a developer, I want a branch switch to create or select its multiplexer session, so that moving between branches is seamless.
13. As a developer, I want sessions distinguished by repository as well as branch, so that identical branch names in different repositories do not collide.
14. As a developer, I want distinct repository and branch identities not to collapse through name sanitization, so that I never land in the wrong worktree.
15. As a developer, I want a newly created branch session to start in the worktree directory, so that its tools operate on the intended checkout.
16. As a developer, I want OpenCode above lazygit and a shell in a new branch session, so that the actual existing layout remains familiar.
17. As a developer, I want the lower layout proportions preserved where practical, so that the new workspace resembles my current one.
18. As a developer, I want to return to an existing branch session without restarting its programs, so that my ongoing work is not interrupted.
19. As a developer, I want my changes to an existing layout left alone, so that session reuse respects my preferences.
20. As a developer, I want session switching to target the appropriate attached client, so that other terminal sessions are not unexpectedly redirected.
21. As a developer, I want a clear failure if session selection cannot be performed safely, so that I am not silently sent to the wrong workspace.
22. As a developer, I want restored panes to retain their working directories and layout, so that I can resume work in context.
23. As a developer, I want each previously running Neovim instance to reopen its saved editing session in its original restored pane, so that I can recover my editing context.
24. As a developer, I want Neovim recovery to occur automatically, so that it matches the current workflow.
25. As a developer, I want normal Neovim exit to clear its recovery registration, so that an intentionally closed editor does not reopen after a restart.
26. As a developer, I want recovery to be guarded by a restored-pane signal and matching pane identity, so that ordinary shells do not unexpectedly launch Neovim.
27. As a developer, I want OpenCode conversation recovery to ask for confirmation, so that an agent does not resume without my consent.
28. As a developer, I want the limits of session recovery explained, so that I do not mistake saved editor context for recovery of unsaved edits.
29. As a developer, I want validation performed against an isolated daemon and temporary sessions, so that my existing terminal sessions are not intentionally altered.
30. As a developer, I want Zellij retained until required behavior is demonstrated, so that I have a working fallback during migration.
31. As a developer, I want package ownership, managed configuration, and active documentation updated consistently after validation, so that fresh setups reflect the new default.
32. As a developer, I want machine-local session state kept out of tracked dotfile-managed tool config, so that personal runtime data and credentials are not committed.

## Implementation Decisions

- TUIOS replaces Zellij as the default multiplexer only after the required isolated validation succeeds. Retire Zellij-specific configuration, integration, package declaration, and active documentation references as part of the completed migration. Preserve historical ADRs as historical records; amend or supersede decisions only if necessary.
- Remove Worktrunk: adopt TUIOS's native worktree handling (`tuios worktree new/ls/rm/diff`, `[worktree] path` and `[worktree] setup` hooks, rail grouping, MERGED column, fan-out) as the replacement. Preserve the sibling worktree convention via the `[worktree] path` template. Drop the post-switch fetch and upstream rebase (TUIOS never fetches). Name sessions with a collision-resistant repo+branch encoding via `--name`; TUIOS's derived `<repo>-<branch>` naming is lossy (`/` becomes `-`). Surface any Worktrunk workflow without a credible TUIOS equivalent for a user decision rather than silently accepting a gap.
- Identify a branch multiplexer session by repository identity and branch identity. The mapping must avoid collisions, including same-named repositories and lossy branch-name sanitization; the exact encoding is an implementation choice.
- Create the OpenCode-over-lazygit-and-shell layout only for a newly created branch session. The current layout, rather than stale descriptive documentation, is the source of truth. Reuse an existing session as-is, without restarting programs or rearranging panes.
- Target the correct attached client when switching from Worktrunk, including the multi-client case. A create-or-reuse switch is a candidate, not a proven integration: prototype client targeting, permissions, creation detection, layout initialization, and error handling before relying on it.
- Configure terminal-input startup and Catppuccin Macchiato appearance where supported. Preserve familiar keybindings and workflows where practical; surface material incompatibilities for a user decision.
- Configure supported OpenCode agent recovery to ask for confirmation, not auto-resume.
- Port the current Neovim session-saving behavior to per-pane recovery. The proposed approach saves an editor session keyed by stable TUIOS pane identity and uses guarded shell startup to reopen it only for a restored pane with a matching file. Clear the recovery registration on normal editor exit. Validate identity stability, automatic reopening, stale-state handling, and the behavior of multiple panes end to end before adopting it.
- Keep saved sessions and other machine-local runtime state outside tracked dotfile-managed tool config. Neovim session files do not guarantee recovery of unsaved buffer contents.
- Keep Homebrew ownership for the multiplexer consistent with the current CLI ownership boundary; use the supported TUIOS formula. Keep bootstrap changes idempotent and do not run bootstrap or home-linking operations without separate permission.
- Update active documentation and relevant glossary vocabulary to describe the resulting workflow accurately.

## Testing Decisions

- Good tests observe externally visible behavior at the highest practical seam, rather than asserting internal implementation details. The agreed primary seam is the end-to-end Worktrunk-to-TUIOS workflow against an isolated daemon and temporary sessions; use focused configuration checks as supplementary verification.
- First prototype the two unverified requirements: selecting the correct attached client and creating or reusing a branch session from the Worktrunk hook, and restoring an actual Neovim editing session in its original pane after daemon restart.
- Exercise distinct repositories with identical branch names and collision-prone names; verify intended cwd, initial three-pane layout and running programs, and reuse without restarting or rearranging. Include multi-client selection and actionable failure behavior.
- Exercise multiple Neovim panes, normal editor exit, ordinary non-restored shell startup, and stale recovery state. Verify OpenCode recovery asks rather than resumes automatically where supported. Avoid relying on unsaved edits surviving.
- Validate existing Worktrunk upstream and sync configuration remains unchanged and that terminal-input startup, theme, and retained key workflows behave as intended. Review any material mismatch with the user.
- Use an isolated daemon and temporary test sessions without intentionally altering existing terminal sessions; verify isolation before restart or other disruptive operations. Do not switch the terminal emulator default or remove Zellij until required validation succeeds.
- Follow the repository's no-maintained-test-suite ADR: use targeted, ad hoc checks, such as syntax and configuration parsing, and report any skipped or blocked checks. Existing repository practice favors these checks rather than maintained test fixtures.

## Out of Scope

- Implementing this migration as part of writing this spec.
- Changing the existing automatic fetch and rebase behavior.
- Guaranteeing recovery of unsaved Neovim buffer contents or arbitrary running processes.
- Automatically resuming OpenCode conversations without confirmation.
- Preserving every cosmetic detail regardless of TUIOS support.
- Running the bootstrap, changing home-directory links, or intentionally disrupting existing sessions without the necessary separate authorization.

## Further Notes

TUIOS restores pane layout and working directories but does not natively restart arbitrary programs. Its session-switching and pane recovery primitives make the proposed design plausible, not yet proven. Validate against the installed version and consult the user if either critical flow or another material requirement fails. Relevant upstream references: [session recovery](https://tuios.dev/docs/sessions#session-resurrection), [daemon-mode CLI](https://tuios.dev/docs/cli-reference/daemon-mode), [agent recovery](https://tuios.dev/docs/agent-inbox#resuming-after-a-restart), and [worktrees](https://tuios.dev/docs/worktrees).

## Amendments

- 2026-11-25 (user decision): **Remove Worktrunk entirely and adopt TUIOS's native worktree handling wholesale** (`worktree new/ls/rm/diff`, `[worktree] path`/`setup`, rail grouping, MERGED column, fan-out). This supersedes every retain-Worktrunk statement above. New worktrees keep the sibling convention via the `[worktree] path` template; the post-switch fetch and upstream rebase is dropped (TUIOS never fetches); collision-resistant session naming via `--name` remains mandatory. TUIOS's derived session name is lossy and must not be relied on. Any former Worktrunk workflow without a credible TUIOS-native equivalent must be surfaced for a user decision, not silently dropped.
