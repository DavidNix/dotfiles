---
name: skill-router
description: Find an installed specialist skill when no visible skill fits, or when the user names a skill missing from the list. Search the local catalog by name or task.
---

# Skill Router

Use a matching visible skill directly. When you need specialist guidance from the local catalog, run the bundled lookup. Substitute the directory containing this SKILL.md for `<skill-dir>` (normally `~/.agents/skills/skill-router`).

```sh
python3 "<skill-dir>/scripts/find.py" 'short task in the user’s words'
python3 "<skill-dir>/scripts/find.py" --name seo-audit
```

Use `--name` for an explicit request, including a skill named by another skill. For a task, include the product, problem and desired action. The lookup returns up to three matches. Read the best fitting `SKILL.md` at the returned path, then apply it to the original request. Resolve its scripts and references relative to that file. Use your existing tool permissions. For a routed design-taste-frontend task, run its documented finish check explicitly.

If the shell is unavailable and you know the exact skill ID, read `~/.local/share/skill-router/current/skills/<id>/SKILL.md` directly (use `$XDG_DATA_HOME` in place of `~/.local/share` when configured). An empty result or a poor match means you can continue the task with your usual tools.
