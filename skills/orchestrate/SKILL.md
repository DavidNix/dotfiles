---
name: orchestrate
description: Use when explicitly asked to orchestrate, build with review, or implement an agreed plan followed by independent review. Use the configured Cenacle builder or the caller for implementation, then run code-review-fix and full verification.
---

# orchestrate

You are the calling agent. Select one builder for implementation. You own
review, fixes and full verification. Treat remaining arguments as additional
review scope.

## Select the builder

The user's prompt takes precedence over the configured builder. If the user
says "build it yourself," implement in the calling session. If they name a
builder (e.g. "have Luna implement this"), follow the `cenacle` skill and
preview only that agent with
`cenacle council --type build --agent NAME --dry-run`. Report an invalid
choice and ask for a replacement.

Without an override, follow the `cenacle` skill and preview
`cenacle council --type build --dry-run` in the target repo.

- If `build` is absent or empty (`unknown type "build"` or
  `no eligible agents for "build"`), implement in the calling session.
- If the preview lists one agent, use it.
- If several builders are configured, including an exclusive-agent conflict,
  ask the user to choose one and preview that selection.

Resolve or report other errors before proceeding. Never silently switch
builders after a failure.

## Prepare

Discover the repo's verification commands and test tiers up front. Resolve
missing information in one round before implementing. Ask for the plan if
none is in context, and clarify any genuine ambiguity about verification.
Otherwise proceed without interruption. Use repo conventions for unforeseen
details and report consequential decisions.

Record the starting SHA with `git rev-parse HEAD`, the staged and unstaged
diffs, and the untracked paths from `git status --porcelain`. Preserve this
baseline through review so you can distinguish prior work from your own.

## Implement

The builder implements the agreed plan, stays in scope, runs focused checks
and commits according to repo conventions. Preserve existing user changes
and leave edits to previously dirty files uncommitted.

For a Cenacle builder, send the plan, these rules, dirty paths and focused
checks in a self-contained brief using the previewed command without
`--dry-run`. Request a summary of changes, commits and test results. Leave
review to the caller. Wait for the builder to finish before editing. Check
its status and inspect commits and working tree changes against the baseline
before retrying or starting review.

## Review and fix

Follow `code-review-fix` once in the current session. Pass the original
baseline, changes since the starting SHA (including your uncommitted and
new files), any additional review scope and any explicit security opt-out.
Exclude unrelated pre-existing changes. Use fresh reviewer sessions without
the plan or conversation history.

Validate and deduplicate the findings yourself and fix all confirmed
non-Critical issues under that skill's commit rules. Carry Critical issues
forward unchanged for the final report. Proceed to full verification without
a second review round.

## Verify and report

Run full verification yourself after the automatic fixes. Discover the
commands from repo instructions, Makefile, package scripts and CI. Include
static analysis, linting, builds, unit and integration tests. Include full
E2E tests when the repo treats them as standard verification or the user
requests them. Follow any scope agreed up front.

Fix and commit regressions you caused. Keep pre-existing failures in separate
commits when fixing them. Apply the same Critical and dirty-file rules to
verification failures. Rerun affected checks.

Give one combined `code-review-fix` report with the implementation commits,
commands run, results and any failures that predated the work. Ask for the
user's decision on Critical findings at the end. After any approved Critical
fixes, rerun full verification and report the results.
