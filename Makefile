# Sources
# https://github.com/mathiasbynens/dotfiles/blob/master/.macos#L143
# https://github.com/manilarome/the-glorious-dotfiles

SHELL := /bin/zsh
export PATH := /opt/homebrew/bin:/opt/homebrew/sbin:$(PATH)

SHELL_SCRIPTS := bin/agent-init bin/agent-mcp bin/chrome-cdp bin/claude-statusline bin/git-strip-claude-trailer bin/oc bin/worktree bin/zed-toggle-test-file script/agent-sandbox.sh script/herdr-plugins.sh script/macos-defaults.sh test/oc.test.sh tmux-init.sh
PYTHON_SCRIPTS := bin/book-ocr script/install-skills.py skills/skill-router/scripts/find.py test/skill-router-eval.py

default: help

.PHONY: help
help: ## Print this help message
	@echo "Available make commands:"; grep -h -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}'

.PHONY: install-scripts
install-scripts: ## Symlink custom scripts to ~/.local/bin
	@echo "Symlinking scripts to ~/.local/bin..."
	@mkdir -p ~/.local/bin
	@rm -f ~/.local/bin/oc-sandbox
	@rm -f ~/.local/bin/claude-sandbox
	@for script in $$PWD/bin/*; do \
		[ -f "$$script" ] || continue; \
		chmod +x "$$script"; \
		ln -sf "$$script" ~/.local/bin/; \
	done
	@echo "Scripts installed successfully"

.PHONY: relink-antigravity
relink-antigravity: ## Merge shared allow rules and link Antigravity CLI settings
	@# Keep trusted workspaces and other machine-specific settings out of Git.
	@set -e; \
	dest=~/.gemini/antigravity-cli/settings.json; \
	shared=antigravity/settings.json; \
	target="$$PWD/antigravity/settings.local.json"; \
	mkdir -p "$$(dirname "$$dest")"; \
	src="$$dest"; \
	[[ -f "$$src" ]] || src="$$target"; \
	[[ -f "$$src" ]] || src="$$shared"; \
	tmp=$$(mktemp "$$target.XXXXXX"); \
	trap 'rm -f "$$tmp"' EXIT; \
	jq -e --slurpfile shared "$$shared" '.permissions.allow += ($$shared[0].permissions.allow - (.permissions.allow // []))' "$$src" > "$$tmp"; \
	mv "$$tmp" "$$target"; \
	ln -sf "$$target" "$$dest"

.PHONY: relink-codex-rules
relink-codex-rules: ## Link shared Codex rules while keeping local approvals private
	@# Codex skips symlinked .rules files, so link the directory.
	@set -e; \
	dest=~/.codex/rules; \
	shared="$$PWD/codex/rules"; \
	mkdir -p ~/.codex; \
	if [[ "$$dest" -ef "$$shared" ]]; then exit 0; fi; \
	if [[ -L "$$dest" || ( -d "$$dest" && -e "$$dest.before-dotfiles" ) ]]; then \
		echo "Check $$dest and $$dest.before-dotfiles before relinking." >&2; exit 1; \
	fi; \
	if [[ -d "$$dest" ]]; then \
		for rule in "$$dest"/*.rules(N.); do \
			target="$$shared/$${rule:t}"; \
			if [[ -e "$$target" ]]; then cmp "$$rule" "$$target"; else cp -p "$$rule" "$$target"; fi; \
		done; \
		mv "$$dest" "$$dest.before-dotfiles"; \
	fi; \
	ln -s "$$shared" "$$dest"

.PHONY: relink
relink: install-scripts herdr-plugins relink-antigravity relink-codex-rules ## Create new symbolic links for dotfiles in this dir to your home dir.
	@echo "Generating links.."
	@# Link all the dotfiles
	find $$PWD -name ".[^.]*" -type f -print0 | xargs -0tJ % ln -sf %  ~
	mkdir -p ~/.config
	rm -f ~/.config/ccstatusline
	@# Link config subdirs/files, except herdr (managed separately below)
	for f in $$PWD/.config/*; do \
		[ "$$(basename "$$f")" = "herdr" ] && continue; \
		ln -sf "$$f" ~/.config; \
	done
	@# herdr: symlink only config.toml (daemon owns the rest of ~/.config/herdr)
	mkdir -p ~/.config/herdr
	ln -sf $$PWD/.config/herdr/config.toml ~/.config/herdr/config.toml
	@# opencode (separate from .config/* to avoid conflicts)
	mkdir -p ~/.config/opencode
	@if [ -L ~/.config/opencode/tui.jsonc ]; then rm ~/.config/opencode/tui.jsonc; fi
	ln -sf $$PWD/opencode/* ~/.config/opencode
	@# Codex: shared config goes in the system layer, which Codex reads but never writes.
	@# ~/.codex/config.toml stays a real per-machine file that Codex owns.
	@if [ -L ~/.codex/config.toml ]; then \
		echo "~/.codex/config.toml is a symlink. Replace it with a real file of machine-specific settings, then re-run."; \
		echo "Recover old entries with: git show c125134:codex/config.toml"; \
		exit 1; \
	fi
	sudo mkdir -p /etc/codex
	sudo ln -sf $$PWD/codex/config.toml /etc/codex/config.toml
	@#Claude Code
	mkdir -p ~/.claude/commands ~/.claude/output-styles
	ln -sf $$PWD/claude/settings.json ~/.claude/settings.json
	ln -sf $$PWD/claude/settings.local.json ~/.claude/settings.local.json
	ln -sf $$PWD/claude/keybindings.json ~/.claude/keybindings.json
	ln -sf $$PWD/claude/output-styles/* ~/.claude/output-styles/

.PHONY: defaults
defaults: ## Defaults is idempotent. Requires reboot. Not compatible with all macOS versions.
	@$$PWD/script/macos-defaults.sh

HOURS ?=
.PHONY: caffeinate
caffeinate: ## Keep the Mac awake for HOURS=<n> hours. Ctrl-C to stop early.
	@if ! [[ "$(HOURS)" =~ ^[1-9][0-9]*$$ ]]; then \
		echo "Usage: make caffeinate HOURS=4"; \
		exit 1; \
	fi
	@echo "Keeping Mac awake for $(HOURS) hours (until $$(date -v+$(HOURS)H '+%H:%M')). Ctrl-C to stop."
	@caffeinate -dims -t $$(( $(HOURS) * 3600 ))

.PHONY: setup
setup: relink ~/.ssh xcode homebrew git pkgs superhuman krew herdr-plugins agent opt-perms ## NOT idempotent. Install necessary tools and programs on a brand new Mac. Work Mac: GIT_EMAIL=you@work.com
	source ~/.zshrc
	@echo "✅ Complete!"

~/.ssh:
	mkdir -p ~/.ssh

.PHONY: xcode
xcode:
	@echo "Installing Xcode command line tools and such"
	xcode-select --install || true

.PHONY: homebrew
homebrew:
	@echo "Installing homebrew..."
	@/bin/bash -c "$$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
	@brew update

GIT_EMAIL ?=
.PHONY: git
git: ## Configure git. GIT_EMAIL overrides the global email in untracked ~/.gitconfig.local
	@if [ -n "$(GIT_EMAIL)" ]; then \
		git config --file ~/.gitconfig.local user.email "$(GIT_EMAIL)"; \
		echo "Git email set to $(GIT_EMAIL) in ~/.gitconfig.local"; \
	fi
	@# This repo is open source: always commit and push as the personal account
	git -C $$PWD config user.email "$$(git config --file $$PWD/.gitconfig user.email)"
	git -C $$PWD remote set-url origin https://DavidNix@github.com/DavidNix/dotfiles.git

.PHONY: pkgs
pkgs: ## Installs command line tools
	@echo "Installing command line tools"
	arch -arm64 brew bundle
	@echo "Cleaning up brew"
	brew cleanup --verbose
	@echo "Installing mise tools"
	mise install

KREW = mise exec -- kubectl krew
.PHONY: krew
krew: ## Installs kubectl krew plugins
	$(KREW) upgrade
	$(KREW) install ctx
	$(KREW) install ns
	$(KREW) install stern

.PHONY: herdr-plugins
herdr-plugins: ## Installs pinned herdr plugins
	@$$PWD/script/herdr-plugins.sh

.PHONY: superhuman
superhuman:
	@echo "Download Superhuman at https://mail.superhuman.com"
	@echo "Send yourself a test email to get Superhuman to register with macOS notification settings."

.PHONY: agent
agent: ## Install Claude Code and setup skills/plugins
	@$$PWD/bin/agent-init

.PHONY: check-clean
check-clean: ## Check if git state is clean
	@git diff-index --quiet HEAD -- || { echo "Error: Git is dirty."; exit 1; }

.PHONY: bash-check
bash-check: ## Run shellcheck and bash -n on FILE=<path>
	@if [ -z "$(FILE)" ]; then \
		echo "Usage: make bash-check FILE=path/to/script"; \
		exit 1; \
	fi
	@shellcheck "$(FILE)"
	@bash -n "$(FILE)"
	@echo "bash-check passed: $(FILE)"

.PHONY: shellcheck
shellcheck: ## Run shellcheck and shell syntax checks on scripts
	@for file in $(SHELL_SCRIPTS); do \
		case "$$(head -n 1 "$$file")" in \
			*zsh*) ;; \
			*) shellcheck "$$file" ;; \
		esac; \
		case "$$(head -n 1 "$$file")" in \
			*bash*) bash -n "$$file" ;; \
			*zsh*) zsh -n "$$file" ;; \
			*) sh -n "$$file" ;; \
		esac; \
	done
	@echo "shellcheck passed"

.PHONY: python-check
python-check: ## Run Python lint, type, and syntax checks on scripts
	@uv sync --locked --group dev
	@if [ -n "$(PYTHON_SCRIPTS)" ]; then \
		uv run ruff check $(PYTHON_SCRIPTS); \
		uv run ty check $(PYTHON_SCRIPTS); \
		uv run python -m py_compile $(PYTHON_SCRIPTS); \
	fi
	@echo "python-check passed"

.PHONY: vet
vet: shellcheck python-check opencode-check mods-check ## Run all repo lint, type, and syntax checks

.PHONY: mods-check
mods-check: ## Validate and test Claude Code mods
	@for mod in claude/mods/*/; do claude plugin validate "$$mod" >/dev/null && claude plugin test "$$mod" || exit; done
	@echo "mods-check passed"

.PHONY: opencode-check
opencode-check: ## Run opencode plugin checks
	@for plugin in opencode/plugins/*.js opencode/cli-plugins/*.js; do node --check "$$plugin" || exit; done
	node --test opencode/test/*.test.js
	node --test test/oc-playwright.test.js

OPT_OWNER ?= $(shell id -un)
OPT_GROUP ?= staff

.PHONY: opt-perms
opt-perms: ## Make OPT_OWNER the owner of /opt and remove legacy metarouter opt access
	@echo "Making $(OPT_OWNER):$(OPT_GROUP) the owner of /opt..."
	@sudo chown -R $(OPT_OWNER):$(OPT_GROUP) /opt
	@sudo chmod -R u+rwX,go-w /opt
	@# Remove the old shared-access user from the legacy opt group if it exists.
	@sudo dseditgroup -o read opt >/dev/null 2>&1 && sudo dseditgroup -o edit -d metarouter opt 2>/dev/null || true
	@echo "/opt is now owned by $(OPT_OWNER):$(OPT_GROUP)"

FEAT_BRANCH := $(shell git rev-parse --abbrev-ref HEAD)
.PHONY: pr
pr: check-clean ## Mimic a local PR from a branch into upstream
	@if [ "$(FEAT_BRANCH)" = "main" ]; then \
		echo "Error: You are on the master branch."; \
		exit 1; \
	fi
	@git checkout master
	@git merge --squash $(FEAT_BRANCH)
