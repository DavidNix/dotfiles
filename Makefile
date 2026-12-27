# The only entry point that can run before mise is installed.
SHELL := /bin/zsh
export PATH := /opt/homebrew/bin:/opt/homebrew/sbin:$(PATH)

# Never run full machine setup by accident on a bare make invocation.
ifeq ($(MAKECMDGOALS),)
$(error Use mise tasks to list commands or make bootstrap for a new Mac)
endif

.PHONY: bootstrap
bootstrap:
	@if ! xcode-select -p >/dev/null 2>&1; then \
		xcode-select --install; \
		echo "Finish installing Command Line Tools and rerun make bootstrap."; exit 1; \
	fi
	@if ! command -v brew >/dev/null; then \
		installer=$$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh) && /bin/bash -c "$$installer"; \
	fi
	brew update
	brew install mise jq
	mise trust ./mise.toml
	mise run --skip-tools setup
