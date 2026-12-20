# dotfiles

Personal dotfiles — Shell, TUIOS, Neovim (standalone and the VS Code Neovim profile), pi (coding agent), and macOS dev tools.

Managed with [Dotbot](https://github.com/anishathalye/dotbot).

## Quick start

```bash
git clone https://github.com/epr3/dotfiles.git
cd dotfiles
git submodule update --init dotbot
./install           # link configs + run bootstrap scripts, including Pi-Bolt + Pi extensions
```

> To install only the config links (skip Homebrew, package installs, git identity, etc.):
> `./install --only link`

## What's inside

| Directory | What |
|---|---|
| `.config/` | Dotfile-managed tool config: tuios, gh-dash, oh-my-posh, lazygit, nvim (standalone + VS Code Neovim profile), ghostty, btop, Superfile, OpenCode, mise, Spaceman |
| `skills/` | Shared agent skills (one neutral source) — linked at `~/.agents/skills`, discovered natively by both Pi and OpenCode |
| `.pi/` | pi coding agent config, themes, extensions |
| `scripts/` | Idempotent bootstrap scripts (Homebrew, mise + locked tools, pnpm, CocoaPods, pi-bolt install/activate + pi extensions, git identity) |
| `dotbot/` | Dotbot submodule for symlink management |

> **Pi runtime migration**: Pi-Bolt — the compiled distribution of Pi — is now the `pi` runtime: Homebrew owns installation and upgrades (`brew upgrade pi-bolt`; declared in the Brewfile), and after activation the PATH-visible entry point makes `pi` launch Pi-Bolt in interactive shells, noninteractive `zsh -c`, and direct executable calls alike (`pi-bolt` also invokes it directly). Bootstrap (`scripts/install-pi-bolt.sh`) activates the entry point automatically on a machine with no existing `pi`; on a machine that already has one it leaves resolution unchanged and prints the validate → activate → rollback steps.
>
> **Rollback**: `scripts/pi-entrypoint.sh deactivate` removes only the entry
> point's `pi` symlink — new shells resolve `pi` to the retained pnpm Pi
> (`~/Library/pnpm/pi`, version 1.5.0) again. Local state — settings, sessions,
> credentials, packages under `~/.pi/agent`, and the agent context store — is
> untouched either way; `brew uninstall pi-bolt` is optional. Re-activate with
> `scripts/pi-entrypoint.sh activate`.
>
> **Terminal migration**: This repository previously managed Alacritty. It now manages Ghostty. The repository changes do not uninstall Alacritty or remove any live home-directory symlinks; those remain until you choose to migrate locally.
>
> **File manager migration**: Launch Superfile directly with `spf`. Its curated configuration is linked at `~/.config/superfile/config.toml`; upstream hotkeys remain unchanged. Repository changes do not uninstall Yazi or remove its existing configuration. See [validation results and safe optional cleanup](docs/superfile-migration.md), including conversion of any old whole-directory Superfile symlink. After those checks pass, remove only a verified obsolete repository-managed Yazi config symlink and uninstall Yazi explicitly with `brew uninstall yazi` if desired. Natural case-insensitive sorting (directories first), file sizes where panel width permits, Neovim, previews, and no change-directory-on-quit are configured. Persistent hidden-file visibility is not exposed by Superfile 1.6.0's configuration schema; hidden files can be toggled with its upstream default hotkey.

## TUIOS workflow

TUIOS is the default multiplexer: Ghostty launches it with the shared
`.zshenv` environment, a session starts ready for typing in terminal mode, and
the built-in **Catppuccin Macchiato** theme matches Ghostty and Neovim. The
built-in **Zellij keybinding preset** keeps the unlock-first habit: `Ctrl-g`
is the leader, then `p` opens pane mode, `t` tab mode, `s` scroll mode, and
`o` session actions. The rail groups sessions by repository.

- `tuios-wt <branch> [base]` creates or reuses a branch session. A new branch
  gets a sibling worktree (`[worktree] path` =
  `{{ repo_path }}/../{{ branch | sanitize }}`) and the familiar layout:
  OpenCode on top, lazygit and a shell below. An existing session is selected
  untouched — no program restarts, no pane rearrangement. Run it inside a TUIOS
  pane to switch that pane's client; outside TUIOS it prints the
  `tuios attach` command.
- `tuios worktree ls` lists worktrees with the MERGED column;
  `tuios worktree diff <session>` shows the worktree's commits;
  `tuios ship merge` lands a branch; `tuios worktree rm` removes the worktree
  and its session but keeps the branch.
- `tuios` attaches to the last session, creating one when none exists. TUIOS
  never fetches or rebases, so synchronize manually when wanted.

After a daemon restart TUIOS restores the layout, pane working directories and
scrollback, and starts a fresh shell in every pane. Neovim reopens its saved
editing session in its original pane automatically (`.config/nvim` plus the
`.zshenv` guard) — saved buffers, splits and tabs, not unsaved buffer contents.
OpenCode conversations are offered as a Resume row and resume only when you
confirm (`resume_agents = "ask"`). `tuios-look-sync.nvim`, which matches the
Neovim colorscheme to the active TUIOS theme, is optional and not installed.

## OpenCode scratch files

`~/.ignore` is linked to this repo's `.ignore`, making `.scratch/` searchable in
projects under your home directory even when Git ignores it. This also applies
to other ripgrep-based tools; Git's ignore rules are unchanged.

OpenCode v2.0.26's `@` file picker needs the exception in each project's root
`.ignore` too. Add these lines to that file, preserving any existing rules:

```gitignore
!.scratch/
!**/.scratch/**
```

Reopen OpenCode in that project to refresh its file index. Projects outside your
home directory also need this local exception for agent searches.

## Post-clone steps

- [Generate SSH key](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/generating-a-new-ssh-key-and-adding-it-to-the-ssh-agent) and add to GitHub
- Update submodules: `git submodule update --recursive --remote`
- Run Pi (`pi`; equivalently `pi-bolt`) and `/login` (or set provider API keys) after the first install
- Open Neovim + VS Code to let extension managers finish setup

## License

MIT
