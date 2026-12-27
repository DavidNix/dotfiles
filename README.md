# Dotfiles

My personal dotfiles repository.

I tried using chezmoi, but I did not like having to add files each time I made a change. Or remembering to use `chezmoi edit`.

I prefer symlinks so I can make a change and then push updates.

## book-ocr (macOS)

Open a book in the Kindle reading view. Run from this repo, or use `make install-scripts` to put the command on your PATH.

```sh
bin/book-ocr --check
bin/book-ocr 2 -o sample.md
```

The count is **screens**, starting at Kindle's numbered page 1. The script uses the English Kindle app's **More options → Go to Page**, verifies page 1 (or location 1 for unnumbered front matter), turns pages through Cua Driver, and transcribes the screenshots with Apple Vision. It writes each completed screen to the same new Markdown file and returns to your original numbered page. Leave Kindle's window size and reading position alone during the export.

Requires Python 3.9+, Amazon Kindle, and [Cua Driver](https://cua.ai/docs/cua-driver/quickstart) with Accessibility and Screen Recording enabled. Apple Vision ships with macOS. There are no Python packages or model downloads to install. Every run checks its dependencies; `--check` runs those checks on their own.

## Rex diff review

After linking your dotfiles, run `make rexdiff` to install [rexdiff](https://github.com/rednafi/rexdiff) with mise's Go toolchain. `make pkgs` includes this step. Press **Ctrl+;** in an agent pane to open or close the diff. Change the shortcut in `.config/rex/rexdiff.lua` and run `rex config reload`. The generated toggle contains the local executable path and stays out of Git.
