# Dotfiles

My personal dotfiles repository.

I tried using chezmoi, but I did not like having to add files each time I made a change. Or remembering to use `chezmoi edit`.

I prefer symlinks so I can make a change and then push updates.

## Setup

On a new Apple Silicon Mac, install the Command Line Tools if prompted by macOS, then run `make bootstrap` from the checkout. For a work Mac use `make bootstrap GIT_EMAIL=you@work.com`. Bootstrap installs Homebrew, mise and jq as needed, trusts this checkout and runs `mise run --skip-tools setup` to defer tool installation until after Homebrew packages. Full setup is a one-time operation. It links files into your home, installs packages, configures Git and changes ownership and permissions under `/opt`. Open a new login shell afterward.

On a configured Mac, review the checkout and run `mise trust ./mise.toml` once if needed. Run `mise run relink-mise` from the permanent checkout to migrate the old tool-version symlink. The full `mise run relink` includes this step. The link at `~/.config/mise/conf.d/dotfiles.toml` shares the tools while leaving the main mise config alone. Task scripts stay in `mise-tasks/`.

Run `mise install` from the repo to use the versions in `mise.lock`. To update one tool within its configured range, run `mise lock --bump node` (replace `node` with the tool name), then `mise install`. Review and commit lockfile changes alongside `mise.toml`. Keep the global lockfile separate so machine-specific packages stay local.

Use `mise tasks` to list commands. Run `mise run pkgs` to refresh packages, `mise run vet` for all checks, `mise run bash-check bin/oc` for one Bash file or `mise run caffeinate 2` to keep the Mac awake for two hours.

## Cenacle

Keep each Mac's roster and command modules in `~/.config/cenacle/`. The [example configuration](examples/cenacle/) lives outside `.config/` so `mise run relink` leaves the local roster alone.

If `readlink ~/.config/cenacle` still points to this checkout's old `.config/cenacle` directory, remove that symlink first. Run `cenacle init` to start fresh or copy the example directory to `~/.config/cenacle` and adapt it. Run `cenacle validate` to check the result.

## book-ocr (macOS)

Open a book in the Kindle reading view. Run from this repo, or use `mise run install-scripts` to put the command on your PATH.

```sh
bin/book-ocr --check
bin/book-ocr 2 -o sample.md
```

The count is **screens**, starting at Kindle's numbered page 1. The script uses the English Kindle app's **More options → Go to Page**, verifies page 1 (or location 1 for unnumbered front matter), turns pages through Cua Driver, and transcribes the screenshots with Apple Vision. It writes each completed screen to the same new Markdown file and returns to your original numbered page. Leave Kindle's window size and reading position alone during the export.

Requires Python 3.9+, Amazon Kindle, and [Cua Driver](https://cua.ai/docs/cua-driver/quickstart) with Accessibility and Screen Recording enabled. Apple Vision ships with macOS. There are no Python packages or model downloads to install. Every run checks its dependencies; `--check` runs those checks on their own.

## Rex plugins

If you downloaded Rex directly, run `brew install --cask --adopt rex-app` to let Homebrew manage the matching app and link the `rex` CLI.

`mise run relink` reloads a running Rex server so it picks up the linked shortcuts. If the generated rexdiff toggle is missing and both tools are installed, relink runs the plugin installer to restore it.

Run `mise run rex-plugins` from the linked checkout to install all configured Rex plugins. `mise run pkgs` includes this step. Installers run one at a time, stop on failure, and finish with `rex config check`.

[rexdiff](https://github.com/rednafi/rexdiff) opens and closes the diff beside your agent with **Ctrl+;**. After changing its version in `mise.toml`, run `mise run rex-plugins` to refresh the executable path in Rex's generated toggle. Change the shortcut in `.config/rex/rexdiff.lua` and run `rex config reload`.

To add a plugin, pin its tool in `mise.toml` and put a repeatable Bash installer in `script/rex-plugins/<name>.sh`. The install task and shell checks discover it automatically. Keep shared settings in `.config/rex/` and ignore generated machine-specific files.
