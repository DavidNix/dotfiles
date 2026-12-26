---
name: code-review-fix
description: Use when explicitly asked for code-review-fix or as the review phase of orchestrate. Run Cenacle code and security reviews in parallel, validate and deduplicate findings, fix and commit confirmed non-Critical issues, and flag Critical issues for the user.
argument-hint: "[files, paths, or branch]"
---

# code-review-fix

You are the caller. Own validation, edits, commits and verification. Never
dispatch a builder or start a council inside a Cenacle child.

## Review

1. Record HEAD and the dirty paths from `git status --porcelain`. Preserve
   any earlier baseline supplied by `orchestrate`. Resolve the arguments
   once using the `code-review` scope rules. Include applicable untracked files.
2. Follow the `cenacle` skill from the target repository. Use Cenacle
   v0.5.0 or later to run both tasks in one council. Preview all configured
   reviewers by default. For a subset, preview again with one `--agent TYPE:NAME`
   for each selected reviewer in each task. If the user explicitly
   opts out of security review, use the single-task instructions below for
   `review` and skip security review entirely, including preview and fallback.

   ```sh
   cenacle council --type review --type security-review --dry-run
   ```

3. Check the agents and guidance under `tasks.review` and
   `tasks["security-review"]`. Prepare separate briefs with the same
   repository, scope and evidence. Read the skills locally and include
   their criteria, severity definitions and findings format.
   - For `review`, use `code-review` to prepare `$code_brief`.
   - For `security-review`, use `security-review` to prepare `$security_brief`.
     Require defensive review of local code only, with `SEC-*` IDs and
     evidence for each finding. Prohibit live probing.

   Each brief must stand alone. Tell reviewers to leave all files unchanged
   and work independently without delegation, tests, builds or linters. Omit conversation history,
   plan summaries and implementation rationale.
4. Start fresh sessions with the previewed arguments. Send one JSON object
   with a nonempty string for each task. Cenacle runs the tasks in parallel.

   ```sh
   jq -n --arg code "$code_brief" --arg security "$security_brief" \
     '{review: $code, "security-review": $security}' |
     cenacle council --type review --type security-review -
   ```

5. Read `tasks[type].agents[name]` for every previewed pair, even on exit 1.
   Check each status and answer. Identify missing or failed replies by task
   and agent. Summarize errors, relevant diagnostics and gaps in coverage.
   Keep usable reports. If a requested task yields no usable reports, run
   only that review locally with its corresponding skill and disclose the
   fallback. Finish all reviews before editing.

### Single task

For a security opt-out, use the commands below. If the combined preview
fails, report the error and preview each requested task separately. Use
the matching type and brief for each successful preview. Apply the same
local fallback for any task that cannot be previewed. Keep the same selection, using
unqualified agent names for a single task.

```sh
cenacle council --type review --dry-run
```

Check the top-level `type`, `agents` and guidance. Prepare the brief as
above, send plain text and read the top-level `agents[name]` results.

```sh
printf '%s\n' "$code_brief" | cenacle council --type review -
```

## Validate and fix

Check every claim against the current code, call paths, tests and requirements.
Treat replies as evidence. Merge reports of the same root cause across
tasks, retaining task type, reviewer name, original ID and affected locations.
Resolve disagreements and assign severity from the evidence. A single
reviewer can uncover a real issue.

- **Critical (`C*`, `SEC-C*`)** — flag for the user and leave unchanged.
  If credible Critical risk remains unresolved, flag the uncertainty too.
- **High, Medium and Low** — fix every confirmed issue, including necessary
  refactoring. Add regression coverage where appropriate.
- **Invalid or unverified** — skip and explain why.
- **Questions** — answer from the code or save for the report.

Commit each fix atomically with its tests after focused checks pass. Follow
the repo's commit style. Stage and commit only the intended paths, preserving
unrelated staged work. Leave fixes to previously dirty files uncommitted.
Never amend, skip hooks, force or push.

Run focused checks over all changes and fix regressions you introduced.
When called by `orchestrate`, return the results to the caller for full
verification and one combined report.

## Report

Lead with Critical risks, locations, possible solutions and your recommendation.
List fixes with commit SHAs, uncommitted changes, skipped findings, reviewer
failures, open questions and check results. Attribute merged findings.

Ask how to handle each Critical issue at the end. Apply only the user's
chosen Critical fixes, checking and committing them the same way.
