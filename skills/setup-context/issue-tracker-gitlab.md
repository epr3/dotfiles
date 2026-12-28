# Issue tracker: GitLab

Issues for this repo live as GitLab issues; specs stay local files under `.scratch/<feature-slug>/spec.md` at the board's recorded artifact location (default: the context home). Use the [`glab`](https://gitlab.com/gitlab-org/cli) CLI for all issue operations.

## Conventions

- **Create an issue**: `glab issue create --title "..." --description "..."`. Use a heredoc for multi-line descriptions. Pass `--description -` to open an editor.
- **Read an issue**: `glab issue view <number> --comments`. Use `-F json` for machine-readable output.
- **List issues**: `glab issue list -O json` with appropriate `--label` filters.
- **Comment on an issue**: `glab issue note <number> --message "..."` (GitLab calls comments "notes")
- **Apply / remove labels**: `glab issue update <number> --label "..."` / `--unlabel "..."`. Multiple labels can be comma-separated or by repeating the flag.
- **Close**: `glab issue close <number>`; `glab issue close` takes no closing comment, so post any explanation as a note first, then close.
- **Merge requests**: GitLab calls PRs "merge requests". Use `glab mr create`, `glab mr view`, `glab mr note create`, etc.: `gh pr ...` with `mr` in place of `pr`, and `note create --message` in place of `comment --body`.

Infer the project from `git remote -v`; `glab` does this automatically when run inside a clone (works for gitlab.com and self-hosted hosts it's authenticated against).

## When a skill says "publish to the issue tracker"

Create a GitLab issue.

## Wayfinding operations

The `wayfinder` map is a single issue titled `wayfinder: <effort>`; child tickets are issues linked from it.

- **Map**: a single issue labelled `wayfinder:map`, holding the Notes / Decisions-so-far / Fog body. `glab issue create --label wayfinder:map`. (On GitLab tiers with native epics, an epic may hold the map instead; a labelled issue works everywhere.)
- **Child ticket**: an issue titled `wayfinder: <decision>`, carrying `Part of #<map>` at the top of its description, linked to the map (`glab issue create --linked-issues <map> --link-type relates_to`), and labels `wayfinder:<type>` (`research`/`prototype`/`grilling`/`task`). Once claimed, the ticket is assigned to the driving dev.
- **Claim before any work**: `glab issue update <n> --assignee @me`, the session's first write, then add a claim comment `claimed_by: <harness>:<session-id>`, using the current harness's session ID if exposed; otherwise generate a unique `<harness>:<timestamp>-<short-random>` token. Prefix the comment with the AI disclaimer (`_Posted by an AI triage agent on behalf of the maintainer._`). Re-read to confirm. Cooperative and best-effort, no silent steal; takeover or release is a comment on the issue; no auto-expiry; the claim is retained on resolve.
- **Blocking**: GitLab's native blocking link, the canonical, UI-visible representation. Add it with the `/blocked_by #<n>` quick action, posted as a note (`glab issue note <child> --message "/blocked_by #<blocker>"`). Native blocking links are a Premium/Ultimate feature; on the free tier (or where unavailable) fall back to a `Blocked by: #<n>, #<n>` line at the top of the description. A ticket is unblocked when every blocker is closed.
- **Frontier**: list the map's children with `glab api projects/:id/issues/<map>/links`, keeping open issues that carry a `wayfinder:<type>` label; drop any with an open blocker: a native `blocked_by` link to an open issue (checked with `glab api projects/:id/issues/<child-iid>/links`), or an open issue in the `Blocked by` line, or an assignee; first in map order wins.
- **Closing a ticket**: post the decision as a note, then close, then update the map's `## Decisions so far` heading with a one-line gist + link.

## When a skill says "fetch the relevant ticket"

Run `glab issue view <number> --comments`.

## Merge requests as a triage surface

**MRs as a request surface: no.** _(Set to `yes` if this repo treats external merge requests as feature requests; `triage` reads this flag.)_

When set to `yes`, MRs run through the same labels and states as issues, using the `glab mr` equivalents:

- **Read an MR**: `glab mr view <number> --comments` and `glab mr diff <number>` for the diff.
- **List external MRs for triage**: `glab mr list -O json`, then keep only MRs whose author is not a project member/owner (a contributor's MR, not a maintainer's in-flight work).
- **Comment / label / close**: `glab mr note create`, `glab mr update --label`/`--unlabel`, `glab mr close`.

Unlike GitHub, GitLab numbers issues and MRs separately, so `#42` is unambiguous once you know which surface the maintainer means.
