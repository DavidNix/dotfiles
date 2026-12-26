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
2. Follow the `cenacle` skill from the target repository. Set `$caller` to
   your Cenacle name followed by any existing exclusions. Preview both
   councils. If the user explicitly opts out of security review, skip
   `security-review` throughout, including preview and fallback.

   ```sh
   cenacle council --from "$caller" --type review --dry-run
   cenacle council --from "$caller" --type security-review --dry-run
   ```

3. Check each preview's type, agents and guidance. Prepare separate briefs
   with the same repository, scope and evidence. Read the skills locally
   and include their criteria, severity definitions and findings format.
   - For `review`, use `code-review` to prepare `$code_brief`.
   - For `security-review`, use `security-review` to prepare `$security_brief`.
     Require defensive review of local code only, with `SEC-*` IDs and
     evidence for each finding. Prohibit live probing.

   Each brief must stand alone. Require independent, read-only review
   without delegation, tests, builds or linters. Omit conversation history,
   plan summaries and implementation rationale.
4. Launch the successfully previewed councils **in parallel**, each in a
   separate process with its own output. Use fresh sessions and preserve
   the previewed exclusions.

   ```sh
   printf '%s\n' "$code_brief" | cenacle council --from "$caller" --type review -
   ```

   ```sh
   printf '%s\n' "$security_brief" | cenacle council --from "$caller" --type security-review -
   ```

5. Wait for every enabled council. Inspect each agent's JSON status and
   answer even on exit 1. Report failed previews and missing or failed
   replies. Keep all successful reports. If an enabled council yields no
   usable reports, disclose the gap and run only that review locally with
   its corresponding skill. Finish all reviews before editing.

## Validate and fix

Check every claim against the current code, call paths, tests and requirements.
Treat replies as evidence. Merge reports of the same root cause across both
councils, retaining task type, reviewer name, original ID and affected locations.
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
