# CLAUDE.md

Guidance for Claude Code when working in this repository.

## Overview

Personal dotfiles repository. Uses symlinks (not chezmoi) so edits in `~/` immediately reflect here.

## Commands

```bash
mise tasks         # Show all commands
mise run relink    # Symlink dotfiles to ~/
make bootstrap     # Full new Mac setup (NOT idempotent)
make bootstrap GIT_EMAIL=you@work.com # Work Mac: global git email in ~/.gitconfig.local
mise run defaults  # Apply macOS preferences (requires reboot)
mise run pkgs      # Install Homebrew packages
mise run rex-plugins # Install all configured Rex plugins
mise run vet       # Run all lint, type, and syntax checks
mise run bash-check bin/script # Validate a bash script
```

## Key Files

| File | Purpose |
|------|---------|
| `Makefile` | New Mac bootstrap |
| `mise.toml` | Shared tool versions |
| `mise-tasks/` | Installation, linking, checks and macOS defaults |
| `Brewfile` | Homebrew packages |
| `.zshrc` | Shell config (plugins, aliases, vi-mode) |
| `.cursor/rules/` | Cursor editor rules |
| `claude/` | Claude Code settings, keybindings, skills |
| `claude/mods/` | Claude Code mods, loaded via `CLAUDE_CODE_PLUGIN_DIRS` in `claude/settings.json` |
| `.config/zed/` | Zed editor config |
| `.config/nvim/` | Neovim config (LazyVim) |
| `bin/agent-init` | Claude Code skills/plugin installer |

Read these files directly for details.

## Workflow

**Add dotfiles:** Stage the file in Git, run `mise run relink`, commit.

**Update packages:** Edit `Brewfile`, run `mise run pkgs`, commit.

**Shell changes:** Edit `.zshrc`, reload with `source ~/.zshrc`.

**Script changes:** After modifying any script, run `mise run vet`. For a single Bash script, `mise run bash-check <file>` is available, but `mise run vet` is required before considering script work complete.

**New scripts:** When adding a new script, add it to the appropriate script list in `mise-tasks/shellcheck` or `mise-tasks/python-check` so `mise run vet` checks it.

**Python dependencies:** Always pin Python package versions exactly in `pyproject.toml` and PEP 723 inline script metadata (use `==`, not `>=`) to reduce supply chain risk. Run `uv lock` after changing Python dependencies.

## Agent Skills/Plugin Maintenance

Custom skills live in `skills/`. Edit the source and run `bin/agent-init --skills-only` to install. The installer uses `uv` and `npx` to stage each source with the Vercel Skills CLI. Each skill in the `TOP_LEVEL` set in `script/install-skills.py` gets a native discovery link. Other active skills are available through the top-level `skill-router` skill. Its catalog lives at `${XDG_DATA_HOME:-$HOME/.local/share}/skill-router/current/skills/`.

Private skills belong in gitignored `skills-private/`. The installer keeps their packages and metadata on the machine. For native discovery, set `discovery: native` under `metadata` in the private skill's frontmatter. Retired local skills go in `archive/skills/`. Add external sources or change public skill placement in `script/install-skills.py`, which `bin/agent-init` calls. `--reset` rebuilds the managed catalog and reconciles its links.
