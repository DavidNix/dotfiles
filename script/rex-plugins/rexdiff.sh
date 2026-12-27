#!/usr/bin/env bash
set -euo pipefail

export GOBIN="$HOME/.local/bin"
go install github.com/rednafi/rexdiff/cmd/rexdiff@v0.5.3
"$GOBIN/rexdiff" install
