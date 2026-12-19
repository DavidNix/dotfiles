# Skill Router plan and installed-skill audit

Installed December 9, 2026. Of the 142 previously managed packages, 13 remain directly discoverable, 128 moved behind `skill-router`, and `glab` moved to the archive. The router brings the managed top-level count to 14.

The names and descriptions advertised by the managed packages went from 49,951 to 3,323 characters, a 93% reduction. Each client formats, truncates, or filters its skill list differently. System, plugin and independently installed skills have their own budgets.

## Top-level skills

| Placement | Skills |
| --- | --- |
| Local top-level | `ai-tdd`, `code-review`, `code-review-fix`, `gh-issues`, `gh-prs`, `git-land`, `netdata`, `orchestrate`, `prototype`, `security-review`, `write-go`, `write-rust` |
| External top-level | `herdr`, `humanizer`, `writing-clearly-and-concisely` |
| New lookup skill | `skill-router` |
| Archived | [glab](archive/skills/glab/SKILL.md) |

The keep list uses the installed names `security-review` and `git-land`. The local `prototype` stays visible and `emil-prototype` goes in the router. The managed version of `skill-creator` goes in the router. Both writing skills are now top-level. The December 9 measurements below predate this change.

## Evaluation results

| Client | Managed entries before → after | Characters in advertised names and descriptions before → after |
| --- | ---: | ---: |
| Codex | 143 → 14 | 50,303 → 3,323 |
| Claude Code | 142 → 14 | 50,957 → 3,421 |
| OpenCode, auto-invocable | 71 → 14 | 25,824 → 3,324 |

Codex previously listed a nested Frontend Slides skill separately. OpenCode previously discovered 142 managed entries and enabled 71 for automatic use. A fresh OpenCode server using this worktree's plugins advertised all 14 managed top-level skills and all 13 account-synced skills for automatic use. The table counts managed entries only.

Fresh Codex subagents answered four prompts once per configuration. The baseline advertised 79 public guides. The routed setup advertised Herdr and Skill Router. Both passed all 12 rubric checks. The three specialist tasks found the Stripe verification guide, the SEO migration audit and the Remotion SRT reference. Each took two additional tool calls through the router. Both Herdr runs opened the visible guide directly. Average time was 31.3 seconds with the router and 26.5 seconds with native discovery. Whole-run token usage averaged 178,809 and 164,178 respectively, including the evaluation harness. [Evaluation prompts](skills/skill-router/evals/evals.json)

The installed lookup resolved all 128 exact names and paths from outside the repository. Task, alias, explicit-only, unknown-name and unrelated-query checks passed. Temporary profiles covered first install, legacy migration, repeat install, source refresh, failure recovery, independent collisions, private skills and scoped reset. `make vet` passed. [Installer and catalog checks](test/skill-router-eval.py)

Two independent review subagents opened the native reviewer skills on a disposable change. The code reviewer caught a skipped final item and the security reviewer identified no security impact. The frontend builder resolved both routed design guides and ran the bundled finish check on a disposable library-hours page. The checker reported 12 findings on its first round, including the missing word “library” in the heading.

## Installer-managed inventory

Before migration, the shared directory held 143 immediate skill packages. The global CLI lock accounted for 141. The installer’s manually renamed `emil-prototype` brought the managed count to 142. The remaining package was an independent `treg` install. The 142 Claude symlinks pointed back to those same managed packages. No `skills-private/*/SKILL.md` was present in this worktree at audit time.

| Installed source | Total | Keep top-level | Route | Archive |
| --- | ---: | --- | --- | --- |
| Local dotfiles | 18 | `ai-tdd`, `code-review`, `code-review-fix`, `gh-issues`, `gh-prs`, `git-land`, `netdata`, `orchestrate`, `prototype`, `security-review`, `write-go`, `write-rust` | `grill-me`, `image-edit`, `image-gen`, `mermaid`, `yagni` | `glab` |
| Corey Haines marketing | 53 | — | `ab-testing`, `ad-creative`, `ads`, `ai-seo`, `analytics`, `aso`, `attribution`, `churn-prevention`, `co-marketing`, `cold-email`, `community-marketing`, `competitor-profiling`, `competitors`, `content-strategy`, `conversion-tracking`, `copy-editing`, `copywriting`, `cro`, `customer-research`, `directory-submissions`, `emails`, `events`, `free-tools`, `image`, `influencer-marketing`, `launch`, `lead-magnets`, `link-building`, `marketing-council`, `marketing-ideas`, `marketing-loops`, `marketing-plan`, `marketing-psychology`, `offers`, `onboarding`, `paywalls`, `popups`, `pricing`, `product-marketing`, `programmatic-seo`, `prospecting`, `public-relations`, `referrals`, `reverse-engineer-marketing`, `revops`, `sales-enablement`, `schema`, `seo-audit`, `signup`, `site-architecture`, `sms`, `social`, `video` | — |
| Nixpowers | 10 | — | `brand-positioning`, `copy-chief`, `copy-critique`, `direct-response-copy`, `funnel-architect`, `headline-writer`, `hook-writer`, `hormozi-offer-writer`, `marketing-compliance`, `storytelling` | — |
| Stripe | 11 | — | `connect-recommend`, `connect-required-verification-information`, `metronome`, `stripe-apps`, `stripe-best-practices`, `stripe-bfcm-dashboard`, `stripe-directory`, `stripe-docs`, `stripe-implementation-planner`, `stripe-pay`, `stripe-projects` | — |
| Emil Kowalski | 22 | — | `animate`, `animate-expo`, `animation-performance`, `animation-vocabulary`, `apple-design`, `ask-emil`, `ask-sonner`, `break-ui`, `choreograph`, `emil-design-eng`, `emil-prototype`, `find-animation-opportunities`, `fix-layout-shift`, `gestures`, `improve-animations`, `interrupt-ui`, `learn-taste`, `mobile-native`, `pick-ui-library`, `remove-animations`, `review-animations`, `write-swift` | — |
| Remotion | 14 | — | `remotion-best-practices`, `remotion-captions`, `remotion-create`, `remotion-docs`, `remotion-elements`, `remotion-interactivity`, `remotion-license`, `remotion-maps`, `remotion-markup`, `remotion-multimedia`, `remotion-render`, `remotion-saas`, `remotion-studio`, `remotion-upgrade` | — |
| Anthropic | 4 | — | `docx`, `pdf`, `skill-creator`, `xlsx` | — |
| Obra and Blader | 2 | `humanizer`, `writing-clearly-and-concisely` | — | — |
| Design Taste, Vercel, Frontend Slides, UI UX Pro Max | 4 | — | `design-taste-frontend`, `frontend-slides`, `ui-ux-pro-max`, `web-design-guidelines` | — |
| Cloudflare, Herdr, Herdr File Viewer, Typefully | 4 | `herdr` | `herdr-file-viewer`, `security-audit`, `typefully` | — |
| **Total** | **142** | **15** | **126** | **1** |

### Other installed and runtime-provided skills

These have a separate owner or are bundled copies of packages counted above. Their presence explains why a client can show more than 14 entries after migration.

| Owner or location | Inventory observed |
| --- | --- |
| Independently installed | `treg` in shared, Claude, Codex, OpenCode and Gemini skill directories. Codex also has `community-discovery` and `event-discovery`. |
| Codex system | `imagegen`, `openai-docs`, `skill-creator`, `skill-installer` advertised in this session. Also installed on disk are `create-statusline` and `review-agent`. Keep the Anthropic and Codex variants of `skill-creator` distinguishable. |
| Codex plugin skills advertised in this session | `documents`, `pdf`, `Presentations`, `Spreadsheets`, `excel-live-control`, `template-creator`, `maintain-space`, `manage-schedules`, `organize-space`, `page-comments`, `write-page`, `create-plugin`, `prepare-plugin-submission`, `update-plugin`, `plugin-management`, `sites`, `sites-remix`, `visualize`, `create-pet`, `pets`, `update-pet`. |
| Bundled names in the Codex list | `humanizer:humanizer` and `frontend-slides:frontend-slides` come from the corresponding installed packages. Frontend Slides also has a nested `SKILL.md`. Count each package once and check both spellings after migration. |
| Claude account sync | `built-in-browser`, `chrome-browser`, `computer-use`, `deep-research`, `docs`, `docx`, `google-workspace`, `import-memory`, `morning`, `pdf`, `pptx`, `resume-tailoring`, `xlsx`. |
| Installed Claude plugins with skill files | Hookify supplies `writing-rules`. The Codex plugin supplies `codex-cli-runtime`, `codex-result-handling`, `gpt-5-4-prompting`. |
| OpenCode runtime | Its live catalog also lists `opencode` and `report` and discovers shared and Claude-synced skills. |

## Implementation

1. **Define the fallback.** Add `skills/skill-router/SKILL.md` with the description “Find an installed specialist skill when no visible skill fits, or when the user names a skill missing from the list. Search the local catalog by name or task.” If a visible skill fits, use it directly. Otherwise the router searches once, reads the selected `SKILL.md` and continues the original task. An empty result lets the agent continue normally. A user can explicitly ask for “skill-router seo-audit” after `seo-audit` leaves the native skill picker.

2. **Give the router a small local search script.** Bundle `scripts/find.py`. Accept either an exact skill name or a short task such as `Stripe connected account verification requirements`. Exact name and known alias matches come first. For free text, rank matching words in the name, source and description, favoring distinctive terms. Return at most three names, short descriptions and absolute skill-file paths. Generate the index locally from installed frontmatter at install time, including folded YAML descriptions. Keep scripts, references and assets with each package. Resolve relative paths from the selected package and use exact-name lookup for skills it references. Five Emil skills mark themselves explicit-only. Return them on explicit request. Routed Stripe and Typefully instructions use the agent's normal tool permissions.

3. **Change placement in `bin/agent-init`.** Keep one source list. Apply the top-level allowlist to each individual skill from every active source, including the local `skills/` collection. Install the allowlisted skills and router globally for the existing Claude Code and OpenCode targets. Default other managed skills, including future additions, to `${XDG_DATA_HOME:-$HOME/.local/share}/skill-router/`. Use the Vercel CLI in project scope from a staging directory outside discovery. For example, all 11 Stripe packages can use `npx --yes skills add https://docs.stripe.com -a opencode --skill '*' -y` from that directory. This produces a project-local `.agents/skills/` and lock. Partition mixed sources before publishing. Use the CLI's single-skill `--rename emil-prototype` for Emil's `prototype`, preserving the local `prototype` and both source identities. Keep private source, installed packages, generated indexes and lock records on the machine. [CLI commands](https://github.com/vercel-labs/skills/blob/main/docs/commands.md) · [Agent paths](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)

4. **Migrate existing installs.** Stage and validate complete packages and their index before switching directories. On the first run, match old entries using configured source, lock record and symlink target, with an explicit check for the untracked Emil alias. Retire verified managed globals and their links after replacement succeeds. Also retire the old managed `glab` installation after checking its contents against the archive. Use only active source directories when building the router index. Preserve locally modified or unrecognized paths and report conflicts. Keep the previous working generation on refresh failure. Make reruns idempotent and scope `--reset` to installer-owned entries in both destinations. Track ownership locally so an absent gitignored private source in a different worktree cannot prune a private installation.

5. **Update workflows that call routed skills.** Give the frontend builder stable catalog paths to `web-design-guidelines` and `design-taste-frontend`. Reading the latter as Markdown bypasses its native Claude Stop hook, so run its bundled finish check explicitly on routed design tasks. The comment pruner and phased-plan command load `writing-clearly-and-concisely` directly. The command can load `gh-issues` by name, as the builders can load `ai-tdd`. [OpenCode agents](opencode/agents) · [OpenCode commands](opencode/commands)

6. **Use OpenCode's default skill discovery.** The installer determines which managed skills have native discovery links. OpenCode applies its own discovery and invocation rules to those skills and to independently installed or account-synced skills. [Installer](script/install-skills.py)

## Acceptance checks

- Use a temporary home to exercise a clean install, migration, repeat install, upstream refresh, interrupted refresh and scoped reset. Check that archived `glab` is absent from both catalogs. Check both prototype names and source identities, a private fixture, and survival of a manually installed fixture. Verify the same local source places `git-land` at the top level and makes `grill-me` discoverable only through the router.
- Inspect fresh Claude Code, OpenCode and Codex catalogs. Count managed packages separately from plugin and synced entries. Confirm the 15 existing top-level skills and router appear, and routed files and nested plugin copies cannot leak into normal discovery. Compare the actual advertised metadata per client before and after.
- Use Skill Creator to evaluate “Which verification information do I need from a Stripe connected account?” and “Our organic search traffic dropped after a migration. Help me audit it.” The router should lead to `connect-required-verification-information` and `seo-audit` respectively. Explicit requests for `humanizer` and `writing-clearly-and-concisely` should load directly. An explicit `herdr` request should go straight to the visible skill. Check an unknown name returns no match and that a routed skill can read a bundled reference or script from a different working directory.
- Exercise an orchestrated review and frontend build. Verify top-level `orchestrate` can delegate to both top-level reviewers and that the frontend builder can use routed design guidance and run its bundled finish check. Check that marketing requests including `copywriting` and `cro` go through the router.
- Compare the routed setup with the current native setup on task completion, lookup accuracy, extra tool calls and startup metadata. Review representative outputs in Skill Creator’s eval viewer. Run `make vet` before rollout.
