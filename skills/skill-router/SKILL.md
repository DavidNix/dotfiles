---
name: skill-router
description: Use this whenever a referenced skill is missing from the visible skill list or fails to load by name. Check the local catalog before reporting it missing, asking the user for a path, or skipping it. This includes skills named by the user, another skill, an agent, a command, or project instructions such as AGENTS.md. Also search by task when no visible skill fits.
---

# Skill Router

Use a matching visible skill directly. When you need specialist guidance from the local catalog, run the bundled lookup. Substitute the directory containing this SKILL.md for `<skill-dir>` (normally `~/.agents/skills/skill-router`).

```sh
python3 "<skill-dir>/scripts/find.py" 'short task in the user’s words'
python3 "<skill-dir>/scripts/find.py" --name seo-audit
```

For any named reference, try `--name` first, even if a visible skill covers a similar task. For a task, include the product, problem and desired action. The lookup returns up to three matches. Read the best fitting `SKILL.md` at the returned path, then apply it to the original request. Resolve its scripts and references relative to that file. Use your existing tool permissions. For a routed design-taste-frontend task, run its documented finish check explicitly.

If the shell is unavailable and you know the exact skill ID, read `~/.local/share/skill-router/current/skills/<id>/SKILL.md` directly (use `$XDG_DATA_HOME` in place of `~/.local/share` when configured). An empty result or a poor match means you can continue the task with your usual tools.
