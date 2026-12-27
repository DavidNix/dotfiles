#!/usr/bin/env bash
set -euo pipefail

rexdiff=$(mise which rexdiff)
"$rexdiff" install
