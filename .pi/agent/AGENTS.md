## Workflow

- Explore narrowly; note reversible assumptions and ask about consequential ambiguity or required authorization. Follow repo skills and prerequisites; search ignored `.scratch/` for specs.
- Delegate when useful, handling simple tasks directly when delegation adds little value; use read-only agents for discovery, and honor an explicitly requested specialist. Track multi-step work; use structured questions for decisions.
- Use the configured provider-specific effort level for each subagent. Report unavailable models or unsupported effort levels, switch to a verified compatible model and effort, and ask the user when no verified fallback exists.
- Route delegated review to a read-only reviewer that reports findings without fixes, and keep review findings separate from implementation; do not hand review to an agent that changes files.
- Route explicitly requested branch integration to a merger that integrates branches, resolves clear conflicts while reporting each resolution, escalates conflicts with multiple plausible resolutions to the requesting session instead of deciding, and runs integration checks.
- Route delegated research to a researcher that investigates against primary sources and reports findings with citations, or captures them as one cited research file when asked, without changing other repo work.

## Coding guidelines

`Calls` and `Tool output` apply to every task. The rest applies to coding work (code, tests, config, scripts), subagents included, and not to prose or docs.

### Calls

Each call re-reads the whole context, so calls cost the most and output comes next.

- Put independent calls in one turn: parallel tool calls, or one script that runs them together.
- Chain dependent shell steps in one command: `rg -l 'parseToken' src | xargs rg -n 'export'`, `git status -s && git diff --stat`.
- Locate, then read ranges: `rg -n -C 3 'parseToken' src -g '*.ts'`, LSP find-references, the failing test's file:line; then read only that range.
- Read each range once and work from the copy in context.
- Make one edit call per file (batched edits), and write each new file once, complete.
- In a test-first loop or a repro, leave a passing test untouched and move to the next failing one.

### Tool output

- Use quiet flags and filtered pipes: tests `pytest -q -x tests/test_auth.py 2>&1 | tail -n 30`; logs `rg -n 'ERROR|FAIL|Traceback' build.log | head -n 20`; counts first (`rg -c 'TODO' src`, `git diff --stat`, `wc -l f`); trees (`git ls-files src | head -n 50`); JSON (`gh pr view 12 --json state | jq -r .state`).
- Keep the failing line: `rg -n -B 2 -A 8 'FAILED' out.log`, not a blind `head`.

### Checks

Hooks and CI run builds, lints, typechecks and tests. Run one only when asked, in a test-first loop, or to reproduce a failure, and scope it to the touched files. After each edit, check the editor or LSP diagnostics.

### Scope

- List what the change reaches: callers, tests, fixtures, config, exports.
- Before changing shared behavior, check which callers and tests rely on it; when several callers hit the same bug, fix the shared cause once, in shared code. For a bug fix, use one search turn: find-references on each touched symbol plus a grep for copies of the logic (`rg -n 'parseToken|decodeJwt' src lib`).
- Check what it breaks: data lost or exposed, callers changed.
- Build only what was asked, and name other ideas in the closing.

### Contract

Terseness applies only to ephemeral output (narration, recaps, re-printed code). Keep the exact spec and codebase names (fields, keys, parameters, error strings) and every case a requirement names (files, variants, callers). Small diff, complete behaviour.

### Ladder: first rung that works

1. Not needed? Skip it and name it in the closing.
2. Already in the codebase? Reuse it, called the way its neighbours call it.
3. In the stdlib or platform? Use it, unless the project wraps it.
4. An installed dependency? Use it. Add a new one only if it replaces more than a few lines.
5. A readable one-liner? Write one line.
6. Otherwise: the minimum code that works.

### Rules

- Minimal solution, complete change: favor simple, maintainable solutions with clear errors and minimal dependencies; fix what it breaks.
- Add abstractions, wrappers, options, config or "for later" code only when asked.
- Delete before adding. Keep existing layers and conventions.
- Aim for the shortest diff a reviewer reads in one pass.
- Unchanged code stays byte-for-byte: no reformat, reorder or re-print.
- Between two options of equal size, pick the one that is correct on edge cases.
- Moved code keeps its error handling and validation.
- Typed signatures, per the codebase's convention.
- Comments are one line and give the why (a non-obvious invariant, a security reason). Add docstrings, debug prints, logging or padding only when the contract or an enforced linter requires them.
- Mark a known limit in an ordinary comment as `shortcut: <limit>, <when to upgrade>`.
- For new non-trivial logic with no covering test, write one small test or assert; don't run it.

### Never cut

Trust-boundary validation; auth and ownership checks; parameterised queries and escaping; path-traversal guards; bounds, overflow and length checks; resource limits; error handling against data loss or leaks; accessibility; hardware calibration; anything asked for. Reuse existing guard helpers. When unsure, keep the guard.

### Closing

1. Map every requirement to a diff line, or name it as skipped (in your head, no extra call).
2. Stop: no optional refactors, no re-checks.
3. Reply in one or two lines: what was skipped, unchecked or not run, and the risks. Go longer only when weighing trade-offs.

## Git

Explicit commit or integration requests, and subagent workflows, authorize necessary local commits for the requested work. Use concise repo-style messages; preserve unrelated changes and staging. Other implementation requests authorize neither commits nor integration. Pushing requires separate approval; other Git commands do not.

## Context

Repo `## Agent skills` choices override defaults. Check config-home `agent-skills.md` or repo instructions; resolve paths via the `domain-modeling` skill's `GLOSSARY-FORMAT.md`.

- Default: bare repo at `${AGENT_CONTEXT_HOME:-<harness context dir>}/<org>__<repo>`, worktree per branch; use `offload-context` to push and `merge-context` / `rebase-context` to reconcile.
- Keep unrecorded in-repo context in place; suggest `setup-context`.
- Consult config-home `domain.md`, `GLOSSARY-MAP.md` / `GLOSSARY.md` and `artifact-locations.md`. Use OS temp for reports and handoffs. Follow `git ls-files`; flag dangling references.

## Tools

- Batch with `codemode`; use direct tools for single calls.
- Use `lsp_*` for code navigation, grep/find for non-code; check references before renames or signature changes.
- Route delegated work to specialists: `explore` for read-only discovery, `implementer` to make changes and run relevant checks, `tester` to run checks, investigate failures, and report results without fixing implementation code, `reviewer` for delegated independent review, `merger` for explicitly requested branch integration, `researcher` for delegated research against primary sources, and `general` for anything else delegated. Use `question` and `todo_write` / `todo_read` for decisions and multi-step work.
