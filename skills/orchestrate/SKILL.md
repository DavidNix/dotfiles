---
name: orchestrate
description: Use when explicitly asked to orchestrate, build with review, or implement an agreed plan followed by independent review. The caller implements, runs code-review-fix through Cenacle, then verifies the whole repository.
argument-hint: "[review scope]"
---

# orchestrate

You implement the agreed plan and own all edits. Use Cenacle for independent
review only. The review configuration selects the models and effort levels.
Treat arguments as additional review scope.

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

Implement the agreed plan yourself. Stay in scope, run focused checks as you
go and commit according to repo conventions. Preserve existing user changes.
Leave edits to previously dirty files uncommitted.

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
