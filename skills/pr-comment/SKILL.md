---
name: pr-comment
description: Turn code-review findings into PR or MR review comments phrased as "Should we" questions. Critical findings get a "Possible critical finding:" prefix and Low findings get a "nit:" prefix. Comments propose no fixes, make no absolute claims, and humanizer and writing-clearly-and-concisely polish each comment. Prints the comments only. It posts draft or live comments only when the arguments contain "draft" or "live". Needs a code review earlier in the session. Use when the user asks for PR comments, review comments, or wants code-review findings turned into comments, or runs /pr-comment.
argument-hint: "[draft|live] [PR/MR number or URL]"
---

# pr-comment

Rewrite each code-review finding as a review comment that asks the author a question. The author owns the change, so the comment raises the concern and leaves the decision and the fix to them.

## Arguments

- `draft`: post the comments as a pending review that only the user can see. The user submits it later.
- `live`: post the comments as a submitted review that the author can see.
- Neither word: print the comments in chat and post nothing. Do this even if the request seems to imply posting. Ask the user to re-run with `draft` or `live` if they want the comments posted.
- Any other argument is the PR/MR number or URL.

## Get the findings

Use the code-review findings already in the conversation. These include `code-review`, `security-review`, and `ondo-review` output, or findings the user pasted.

If the session has no code review, tell the user "No code review in this session. Run a code review first." and stop. Do not run a review yourself and do not post anything.

Check each finding in the code before you write a comment for it. Drop a finding that is not true, and tell the user that you dropped it and why.

## Write each comment

**Ask a "Should we" question.** Start the comment with "Should we" (after the prefix, where one applies). Name the concern and its consequence in the question. Put supporting context in one or two short sentences after the question.

**Present no solution.** Remove the "Possible solutions", "Recommended solution", and fixed-code examples of the finding. The question can name the gap, such as "handle a nil `cfg`". It must not name an implementation, such as "add a nil check that returns `ErrNoConfig`". This leaves the design to the author.

**Make no ultimatums.** Do not write "must", "need to", "blocking", "required", "before merge", or "I won't approve until". The question carries the concern.

**Make no assumptions or absolutes.** The reviewer can misread the code, so every claim stays open to correction. Write "could", "might", or "it looks like" in place of "will", "always", "never", or "breaks". Do not guess at the author's intent, and do not state the author's knowledge, such as "you forgot" or "obviously".

**Name a severity only with these prefixes.** Do not write "Critical", "High", "Medium", "Low", or the finding ID in a comment. Use only these prefixes:

- Critical (`C*`, `SEC-C*`): start with `Possible critical finding: `.
- Low (`L*`, `SEC-L*`) and anything below Low, such as Info or style-only notes: start with `nit: `.
- High, Medium, and Question findings: no prefix.

**Use examples with judgement.** An example helps when the problem is hard to see from the question alone. Good uses are an input that breaks the code, a call sequence that races, or a short snippet that reproduces the bug. Show the problem, never the fix. Leave the example out when the question is clear without it, and leave it out of most nits.

**Polish the text.** After you draft all comments, apply the `humanizer` skill and then the `writing-clearly-and-concisely` skill to every comment. Keep the prefixes, the "Should we" start, the no-solution rule, and the no-absolutes rule through both passes.

### Examples

Finding, H2: `parseConfig` dereferences `cfg.Timeout` without a nil check, so an empty file panics. Fix: return `ErrEmptyConfig` early.

> Should we handle an empty config file in `parseConfig`? It looks like an empty file gives a nil `cfg`, and `cfg.Timeout` could then panic at startup.

Finding, L1: variable `tmp` is unclear. Fix: rename it to `pendingOrders`.

> nit: Should we give `tmp` a name that says what it holds?

Finding, C1: two workers can claim the same job, because `claimJob` reads and then updates without a lock. Fix: use `SELECT ... FOR UPDATE`.

> Possible critical finding: Should we make the job claim in `claimJob` safe when two workers run at the same time? If I read this right, this order could let both workers take job 42:
>
> ```
> worker A: SELECT status → 'ready'
> worker B: SELECT status → 'ready'
> worker A: UPDATE status = 'claimed'
> worker B: UPDATE status = 'claimed'
> ```

## Output

Print every comment in chat, grouped by file, with `path:line` and the source finding ID. Comments that do not map to a line go in a separate group for the review body.

Flag Critical findings to the user in chat, even though the posted comments only say "Possible critical finding". Before the comment list, add a "Critical findings" section that lists each one with its finding ID, `path:line`, and a one-line summary. The user then sees them before they post. Leave the section out when there are no Critical findings. This section is for the user only, so never post it.

## Post (only with `draft` or `live`)

Find the PR/MR from the arguments or the current branch. Attach each comment to its line when the line is in the diff. Put the other comments in the review body. Never approve or request changes.

**GitHub:** send one request with `gh api repos/{owner}/{repo}/pulls/{number}/reviews --method POST --input <file>`. The JSON holds `commit_id` (the PR head SHA), `body`, and `comments` with `path`, `line`, `side: "RIGHT"`, and `body`.

- `draft`: leave out `event`. GitHub saves the review as pending.
- `live`: set `event` to `"COMMENT"`.

**GitLab:** follow the `glab` skill.

- `draft`: use the `draft_notes` endpoint.
- `live`: use the `discussions` endpoint with the same `position` data.

After you post, give the user the PR/MR URL and the number of comments posted. For `draft`, tell the user that the review stays pending until they submit it.
