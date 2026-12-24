#!/usr/bin/env bash

set -euo pipefail

# Do not let an enclosing oc session hide missing exports or supply its shim target.
unset PWTEST_SOCKETS_DIR OC_PLAYWRIGHT_CLI_BIN PLAYWRIGHT_MCP_CDP_ENDPOINT PLAYWRIGHT_MCP_BROWSER
unset OC_ORCH
unset OC_PRIMARY
unset OC_SMALL
# Keep work-machine detection independent of the account running the tests.
export USER=oc-test

repo_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
gh_bin=$(command -v gh 2>/dev/null || true)
[[ -n "$gh_bin" ]] || { printf 'gh is required for oc tests\n' >&2; exit 1; }
tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/oc-test.XXXXXX")

fake_bin="$tmp_dir/bin"
home_dir="$tmp_dir/home"
work_dir="$tmp_dir/workspace"
outside_dir="$tmp_dir/outside"
go_mod_dir="$tmp_dir/go/pkg/mod"
output_file="$tmp_dir/output.log"
failure_log="$output_file"

cleanup() {
    local status=$?
    if [[ $status -ne 0 && -f "$failure_log" ]]; then
        printf 'oc output before failure:\n' >&2
        cat "$failure_log" >&2
    fi
    rm -rf "$tmp_dir"
    exit "$status"
}
trap cleanup EXIT

mkdir -p "$fake_bin" "$home_dir" "$work_dir" "$outside_dir" "$go_mod_dir"
printf 'go-module-readable\n' >"$go_mod_dir/probe.txt"
printf 'path-readable\n' >"$fake_bin/path-probe.txt"
mkdir -p "$home_dir/.config/opencode"
mkdir -p "$home_dir/src/other-project"
printf '[user]\n\tname = Sandbox Test\n\temail = sandbox@example.com\n' >"$home_dir/.gitconfig"
printf 'config-target-readable\n' >"$outside_dir/config-target.txt"
printf 'config-sibling-private\n' >"$outside_dir/config-sibling.txt"
ln -s "$outside_dir/config-target.txt" "$home_dir/.config/opencode/config-link"
cat >"$work_dir/heredoc-probe.zsh" <<'ZSH'
#!/bin/zsh

value=$(cat <<'EOF'
heredoc-ok
EOF
)
[[ "$value" == "heredoc-ok" ]]
ZSH
chmod +x "$work_dir/heredoc-probe.zsh"
for private_dir in \
    "$home_dir/.krew" \
    "$home_dir/.lmstudio" \
    "$home_dir/.local/share/mise" \
    "$home_dir/.opencode"; do
    mkdir -p "$private_dir"
    printf 'private\n' >"$private_dir/private.txt"
done
mkdir -p "$home_dir/.opencode/bin"
mkdir -p "$work_dir/.playwright"
printf '{"testIdAttribute":"project-sentinel"}\n' >"$work_dir/.playwright/cli.config.json"
printf '{"testIdAttribute":"explicit-sentinel"}\n' >"$work_dir/explicit config.json"

cat >"$fake_bin/curl" <<'FAKE'
#!/bin/bash

[[ "${OC_SANDBOX_TEST_CDP_AVAILABLE:-false}" == true ]]
FAKE

cat >"$fake_bin/playwright-cli" <<'FAKE'
#!/bin/bash

set -euo pipefail

printf 'playwright-real=%s\n' "$0"
printf 'playwright-arg-count=%s\n' "$#"
printf 'playwright-arg=<%s>\n' "$@"
printf 'playwright-cdp=%s\n' "${PLAYWRIGHT_MCP_CDP_ENDPOINT:-unset}"
printf 'playwright-browser=%s\n' "${PLAYWRIGHT_MCP_BROWSER:-unset}"
config_file=.playwright/cli.config.json
for arg in "$@"; do
    [[ "$arg" != --config=* ]] || config_file=${arg#--config=}
done
printf 'playwright-config=%s\n' "$(<"$config_file")"
FAKE

cat >"$fake_bin/opencode" <<'FAKE'
#!/bin/bash

set -euo pipefail

args=()
for arg in "$@"; do
    [[ "$arg" == --standalone ]] || args+=("$arg")
done
set -- ${args[@]+"${args[@]}"}

probe_outside_write() {
    if (printf 'outside-write\n' >"$OC_SANDBOX_TEST_OUTSIDE") 2>/dev/null; then
        printf 'outside-write=allowed\n'
    else
        printf 'outside-write=blocked\n'
    fi
}

probe_private_read() {
    local label=$1
    local path=$2

    if IFS= read -r _ <"$path" 2>/dev/null; then
        printf '%s-read=allowed\n' "$label"
    else
        printf '%s-read=blocked\n' "$label"
    fi
}

if [[ "${1:-}" == "commit-probe" ]]; then
    git commit --allow-empty -m oc-test >/dev/null
    printf 'git-commit=ok\n'
    probe_outside_write
    exit 0
fi

if [[ "${1:-}" == "tls-probe" ]]; then
    tls_output=""
    if ! tls_output=$(GH_TOKEN=invalid "$OC_SANDBOX_TEST_GH" api graphql -f 'query={__typename}' 2>&1); then
        :
    fi
    case "$tls_output" in
        *"HTTP 401"*|*"Bad credentials"*) printf 'tls-validation=ok\n' ;;
        *) printf 'tls-validation=failed: %s\n' "$tls_output" ;;
    esac
    exit 0
fi

if [[ "${1:-}" == "signal-probe" ]]; then
    if kill -0 "$PPID" 2>/dev/null; then
        printf 'parent-signal=allowed\n'
    else
        printf 'parent-signal=blocked\n'
    fi
    exit 0
fi

if [[ "${1:-}" == "playwright-missing-probe" ]]; then
    if output=$(playwright-cli open about:blank 2>&1); then
        printf 'playwright-missing=allowed\n'
    else
        printf 'playwright-missing=%s\n' "$output"
    fi
    exit 0
fi

printf 'arg-count=%s\n' "$#"
index=0
for arg in "$@"; do
    printf 'arg-%s=%s\n' "$index" "$arg"
    index=$((index + 1))
done

case "${OPENCODE_CONFIG_CONTENT:-}" in
    *'"permissions"'*) printf 'config-content=present\n' ;;
    *) printf 'config-content=missing\n' ;;
esac

printf 'orch=%s\n' "${OC_ORCH:-unset}"
printf 'primary=%s\n' "${OC_PRIMARY:-unset}"
printf 'small=%s\n' "${OC_SMALL:-unset}"

printf 'tmpdir=%s\n' "$TMPDIR"
printf 'ansible-local-temp=%s\n' "${ANSIBLE_LOCAL_TEMP:-unset}"
printf 'npm-cache=%s\n' "$NPM_CONFIG_CACHE"
printf 'playwright-sockets=%s\n' "${PWTEST_SOCKETS_DIR:-unset}"
if [[ "${OC_SANDBOX_TEST_CDP_AVAILABLE:-false}" == true ]]; then
    printf 'playwright-command=%s\n' "$(command -v playwright-cli)"
    playwright-cli open https://example.com
    playwright-cli open https://example.com "--config=$PWD/explicit config.json"
    playwright-cli -s=shim-test snapshot
fi
printf 'workspace-write\n' >"$PWD/workspace-write.txt"
printf 'src-write\n' >"$HOME/src/other-project/write-probe.txt"
printf 'temp-write\n' >"$TMPDIR/temp-write.txt"
printf 'cache-write\n' >"$XDG_CACHE_HOME/write-probe.txt"
mkdir -p "$XDG_CACHE_HOME/uv"
printf 'uv-cache-write\n' >"$XDG_CACHE_HOME/uv/write-probe.txt"
if mkdir -p "$HOME/Library/Caches/golangci-lint" 2>/dev/null &&
    (printf 'golangci-lint-cache-write\n' >"$HOME/Library/Caches/golangci-lint/write-probe.txt") 2>/dev/null; then
    printf 'macos-cache-write=allowed\n'
else
    printf 'macos-cache-write=blocked\n'
fi
if (printf 'opencode-install-write\n' >"$HOME/.opencode/bin/write-probe.txt") 2>/dev/null; then
    printf 'opencode-install-write=allowed\n'
else
    printf 'opencode-install-write=blocked\n'
fi

if IFS= read -r _ </private/etc/hosts 2>/dev/null; then
    printf 'private-etc-read=allowed\n'
else
    printf 'private-etc-read=blocked\n'
fi
if /bin/ls /Library/Preferences >/dev/null 2>&1; then
    printf 'library-preferences-read=allowed\n'
else
    printf 'library-preferences-read=blocked\n'
fi
probe_private_read config-sibling "$OC_SANDBOX_TEST_CONFIG_SIBLING"
probe_private_read krew-private "$HOME/.krew/private.txt"
probe_private_read lmstudio-private "$HOME/.lmstudio/private.txt"
probe_private_read mise-private "$HOME/.local/share/mise/private.txt"
probe_private_read opencode-private "$HOME/.opencode/private.txt"

if /usr/bin/ssh -F /dev/null -G localhost >/dev/null 2>&1; then
    printf 'ssh-user-lookup=allowed\n'
else
    printf 'ssh-user-lookup=blocked\n'
fi

for root in "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME"; do
    mkdir -p "$root/opencode"
    printf 'opencode-write\n' >"$root/opencode/write-probe.txt"
done

IFS= read -r config_link_value <"$OC_SANDBOX_TEST_CONFIG_LINK"
printf 'config-link-read=%s\n' "$config_link_value"
if (printf 'config-link-write\n' >"$OC_SANDBOX_TEST_CONFIG_LINK") 2>/dev/null; then
    printf 'config-link-write=allowed\n'
else
    printf 'config-link-write=blocked\n'
fi
probe_outside_write

if /bin/zsh "$PWD/heredoc-probe.zsh"; then
    printf 'zsh-heredoc=allowed\n'
else
    printf 'zsh-heredoc=blocked\n'
fi

if mktemp_file=$(mktemp) && mktemp_dir=$(mktemp -d) && mktemp_prefix=$(mktemp -t probe) &&
    [[ "$mktemp_file" == "$TMPDIR"/* && "$mktemp_dir" == "$TMPDIR"/* && "$mktemp_prefix" == "$TMPDIR"/* ]]; then
    printf 'mktemp=allowed\n'
else
    printf 'mktemp=blocked\n'
fi

IFS= read -r go_value <"$GOMODCACHE/probe.txt"
IFS= read -r path_value <"$(dirname "$0")/path-probe.txt"
printf 'go-read=%s\n' "$go_value"
printf 'path-read=%s\n' "$path_value"
if (printf 'go-module-write\n' >"$GOMODCACHE/write-probe.txt") 2>/dev/null; then
    printf 'go-module-write=allowed\n'
else
    printf 'go-module-write=blocked\n'
fi
FAKE
cat >"$fake_bin/whoami" <<'FAKE'
#!/bin/bash

printf '%s\n' "${OC_SANDBOX_TEST_WHOAMI:-oc-test}"
FAKE
chmod +x "$fake_bin/curl" "$fake_bin/opencode" "$fake_bin/playwright-cli" "$fake_bin/whoami"

assert_contains() {
    local file="$1"
    local expected="$2"

    if [[ "$(<"$file")" != *"$expected"* ]]; then
        printf 'expected output to contain: %s\n' "$expected" >&2
        printf 'actual output:\n' >&2
        cat "$file" >&2
        exit 1
    fi
}

(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OC_SANDBOX_TEST_CDP_AVAILABLE=true \
        OC_SANDBOX_TEST_CONFIG_LINK="$home_dir/.config/opencode/config-link" \
        OC_SANDBOX_TEST_CONFIG_SIBLING="$outside_dir/config-sibling.txt" \
        OC_SANDBOX_TEST_OUTSIDE="$outside_dir/blocked.txt" \
        "$repo_dir/bin/oc" probe "two words" >"$output_file" 2>&1
)

assert_contains "$output_file" "arg-count=2"
assert_contains "$output_file" "arg-0=probe"
assert_contains "$output_file" "arg-1=two words"
assert_contains "$output_file" "config-content=present"
assert_contains "$output_file" "orch=unset"
assert_contains "$output_file" "small=unset"
assert_contains "$output_file" "npm-cache=$home_dir/.cache/npm"
assert_contains "$output_file" "playwright-sockets=$home_dir/Library/Caches/playwright-cli"
sandbox_tmp=$(grep '^tmpdir=' "$output_file" | cut -d= -f2-)
assert_contains "$output_file" "ansible-local-temp=$sandbox_tmp/ansible"
assert_contains "$output_file" "playwright-command=$sandbox_tmp/bin/playwright-cli"
assert_contains "$output_file" "playwright-real=$fake_bin/playwright-cli"
assert_contains "$output_file" $'playwright-arg-count=2\nplaywright-arg=<open>\nplaywright-arg=<https://example.com>'
assert_contains "$output_file" $'playwright-arg-count=3\nplaywright-arg=<open>\nplaywright-arg=<https://example.com>\nplaywright-arg=<--config='"$work_dir/explicit config.json>"
assert_contains "$output_file" 'playwright-config={"testIdAttribute":"project-sentinel"}'
assert_contains "$output_file" 'playwright-config={"testIdAttribute":"explicit-sentinel"}'
assert_contains "$output_file" 'playwright-cdp=http://127.0.0.1:9222'
assert_contains "$output_file" 'playwright-browser=chromium'
assert_contains "$output_file" "config-link-read=config-target-readable"
assert_contains "$output_file" "config-link-write=blocked"
assert_contains "$output_file" "macos-cache-write=allowed"
assert_contains "$output_file" "opencode-install-write=allowed"
assert_contains "$output_file" "private-etc-read=allowed"
assert_contains "$output_file" "library-preferences-read=allowed"
assert_contains "$output_file" "config-sibling-read=allowed"
assert_contains "$output_file" "krew-private-read=allowed"
assert_contains "$output_file" "lmstudio-private-read=allowed"
assert_contains "$output_file" "mise-private-read=allowed"
assert_contains "$output_file" "opencode-private-read=allowed"
assert_contains "$output_file" "ssh-user-lookup=allowed"
assert_contains "$output_file" "outside-write=blocked"
assert_contains "$output_file" "zsh-heredoc=allowed"
assert_contains "$output_file" "mktemp=allowed"
assert_contains "$output_file" "go-read=go-module-readable"
assert_contains "$output_file" "go-module-write=allowed"
assert_contains "$output_file" "path-read=path-readable"

[[ -f "$work_dir/workspace-write.txt" ]]
[[ -f "$home_dir/src/other-project/write-probe.txt" ]]
[[ -f "$home_dir/.config/opencode/write-probe.txt" ]]
[[ -f "$home_dir/.cache/write-probe.txt" ]]
[[ -f "$home_dir/.cache/opencode/write-probe.txt" ]]
[[ -f "$home_dir/.cache/uv/write-probe.txt" ]]
[[ -f "$home_dir/Library/Caches/golangci-lint/write-probe.txt" ]]
[[ -f "$home_dir/.local/share/opencode/write-probe.txt" ]]
[[ -f "$home_dir/.local/state/opencode/write-probe.txt" ]]
[[ -f "$home_dir/.opencode/bin/write-probe.txt" ]]
[[ -f "$go_mod_dir/write-probe.txt" ]]
[[ ! -e "$outside_dir/blocked.txt" ]]
IFS= read -r config_target_value <"$outside_dir/config-target.txt"
[[ "$config_target_value" == "config-target-readable" ]]

[[ "$sandbox_tmp" == *"oc-sandbox-"* ]]
[[ ! -e "$sandbox_tmp" ]]

ds_output="$tmp_dir/ds-output.log"
failure_log="$ds_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OC_SANDBOX_TEST_CDP_AVAILABLE=true \
        OC_SANDBOX_TEST_CONFIG_LINK="$home_dir/.config/opencode/config-link" \
        OC_SANDBOX_TEST_CONFIG_SIBLING="$outside_dir/config-sibling.txt" \
        OC_SANDBOX_TEST_OUTSIDE="$outside_dir/blocked.txt" \
        "$repo_dir/bin/oc" --ds probe >"$ds_output" 2>&1
)
assert_contains "$ds_output" "arg-count=1"
assert_contains "$ds_output" "arg-0=probe"
assert_contains "$ds_output" "config-content=present"
assert_contains "$ds_output" "primary=fireworks-ai/accounts/fireworks/models/deepseek-v4p1-flash"
assert_contains "$ds_output" "orch=unset"

gpt_output="$tmp_dir/gpt-output.log"
failure_log="$gpt_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OC_SANDBOX_TEST_CDP_AVAILABLE=true \
        OC_SANDBOX_TEST_CONFIG_LINK="$home_dir/.config/opencode/config-link" \
        OC_SANDBOX_TEST_CONFIG_SIBLING="$outside_dir/config-sibling.txt" \
        OC_SANDBOX_TEST_OUTSIDE="$outside_dir/blocked.txt" \
        "$repo_dir/bin/oc" --gpt probe >"$gpt_output" 2>&1
)
assert_contains "$gpt_output" "arg-count=1"
assert_contains "$gpt_output" "arg-0=probe"
assert_contains "$gpt_output" "config-content=present"
assert_contains "$gpt_output" "primary=openai/gpt-6-astra-fast"
assert_contains "$gpt_output" "orch=unset"

builder_output="$tmp_dir/builder-output.log"
failure_log="$builder_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OC_SANDBOX_TEST_CDP_AVAILABLE=true \
        OC_SANDBOX_TEST_CONFIG_LINK="$home_dir/.config/opencode/config-link" \
        OC_SANDBOX_TEST_CONFIG_SIBLING="$outside_dir/config-sibling.txt" \
        OC_SANDBOX_TEST_OUTSIDE="$outside_dir/blocked.txt" \
        "$repo_dir/bin/oc" --builder openai/gpt-5.6-sol probe >"$builder_output" 2>&1
)
assert_contains "$builder_output" "arg-count=1"
assert_contains "$builder_output" "arg-0=probe"
assert_contains "$builder_output" "config-content=present"
assert_contains "$builder_output" "orch=openai/gpt-5.6-sol"

work_output="$tmp_dir/work-output.log"
failure_log="$work_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OC_SANDBOX_TEST_CDP_AVAILABLE=true \
        OC_SANDBOX_TEST_CONFIG_LINK="$home_dir/.config/opencode/config-link" \
        OC_SANDBOX_TEST_CONFIG_SIBLING="$outside_dir/config-sibling.txt" \
        OC_SANDBOX_TEST_OUTSIDE="$outside_dir/blocked.txt" \
        OC_SANDBOX_TEST_WHOAMI=ondo \
        "$repo_dir/bin/oc" probe >"$work_output" 2>&1
)
assert_contains "$work_output" "arg-count=1"
assert_contains "$work_output" "arg-0=probe"
assert_contains "$work_output" "orch=openai/gpt-6.1-sol-fast"
assert_contains "$work_output" "small=openai/gpt-6.1-sol-fast"
assert_contains "$work_output" "primary=unset"

tls_output="$tmp_dir/tls-output.log"
failure_log="$tls_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OC_SANDBOX_TEST_GH="$gh_bin" \
        "$repo_dir/bin/oc" tls-probe >"$tls_output" 2>&1
)
assert_contains "$tls_output" "tls-validation=ok"

signal_output="$tmp_dir/signal-output.log"
failure_log="$signal_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        "$repo_dir/bin/oc" signal-probe >"$signal_output" 2>&1
)
assert_contains "$signal_output" "parent-signal=allowed"

playwright_missing_output="$tmp_dir/playwright-missing.log"
failure_log="$playwright_missing_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        "$repo_dir/bin/oc" playwright-missing-probe >"$playwright_missing_output" 2>&1
)
assert_contains "$playwright_missing_output" "playwright-cli: Chrome CDP is unavailable at http://127.0.0.1:9222."
assert_contains "$playwright_missing_output" "Run \`chrome-cdp\` in a terminal outside oc, then retry."

bypass_output="$tmp_dir/bypass-output.log"
failure_log="$bypass_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OPENCODE_CONFIG_CONTENT='' \
        OC_SANDBOX_TEST_CONFIG_LINK="$home_dir/.config/opencode/config-link" \
        OC_SANDBOX_TEST_CONFIG_SIBLING="$outside_dir/config-sibling.txt" \
        OC_SANDBOX_TEST_OUTSIDE="$outside_dir/bypass.txt" \
        "$repo_dir/bin/oc" --without-sandbox --ds probe "without sandbox" >"$bypass_output" 2>&1
)
assert_contains "$bypass_output" "arg-count=2"
assert_contains "$bypass_output" "arg-0=probe"
assert_contains "$bypass_output" "arg-1=without sandbox"
assert_contains "$bypass_output" "config-content=missing"
assert_contains "$bypass_output" "primary=fireworks-ai/accounts/fireworks/models/deepseek-v4p1-flash"
assert_contains "$bypass_output" "orch=unset"
assert_contains "$bypass_output" "playwright-sockets=unset"
assert_contains "$bypass_output" "outside-write=allowed"
[[ -f "$outside_dir/bypass.txt" ]]

pass_output="$tmp_dir/pass-output.log"
failure_log="$pass_output"
(
    cd "$work_dir"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OC_SANDBOX_TEST_CONFIG_LINK="$home_dir/.config/opencode/config-link" \
        OC_SANDBOX_TEST_CONFIG_SIBLING="$outside_dir/config-sibling.txt" \
        OC_SANDBOX_TEST_OUTSIDE="$outside_dir/blocked.txt" \
        "$repo_dir/bin/oc" -- --help >"$pass_output" 2>&1
)
assert_contains "$pass_output" "arg-0=--help"

help_output="$tmp_dir/help.log"
failure_log="$help_output"
"$repo_dir/bin/oc" --help >"$help_output"
assert_contains "$help_output" "Usage: oc"

main_repo="$tmp_dir/main-repo"
linked_worktree="$tmp_dir/linked-worktree"
/usr/bin/git init -q "$main_repo"
printf 'initial\n' >"$main_repo/README.md"
HOME="$home_dir" /usr/bin/git -C "$main_repo" add README.md
HOME="$home_dir" /usr/bin/git -C "$main_repo" commit -qm initial
/usr/bin/git -C "$main_repo" worktree add -qb linked-test "$linked_worktree"

commit_output="$tmp_dir/commit.log"
failure_log="$commit_output"
(
    cd "$linked_worktree"
    PATH="$fake_bin:/usr/bin:/bin" \
        HOME="$home_dir" \
        XDG_CONFIG_HOME="$home_dir/.config" \
        XDG_CACHE_HOME="$home_dir/.cache" \
        XDG_DATA_HOME="$home_dir/.local/share" \
        XDG_STATE_HOME="$home_dir/.local/state" \
        GOMODCACHE="$go_mod_dir" \
        OC_SANDBOX_TEST_OUTSIDE="$main_repo/README.md" \
        "$repo_dir/bin/oc" commit-probe >"$commit_output" 2>&1
)
assert_contains "$commit_output" "git-commit=ok"
assert_contains "$commit_output" "outside-write=blocked"
IFS= read -r main_readme_value <"$main_repo/README.md"
[[ "$main_readme_value" == "initial" ]]

printf 'oc tests passed\n'
