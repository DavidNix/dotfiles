#!/usr/bin/env python3
"""Exercise the installer in a temporary home and optionally evaluate a full installed catalog."""
import argparse
from contextlib import redirect_stdout
import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("install_skills", ROOT / "script/install-skills.py")
assert spec and spec.loader
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)


def fixture_skill(root, name, description):
    folder = root / name
    folder.mkdir(parents=True)
    (folder / "SKILL.md").write_text(f"---\nname: {name}\ndescription: >-\n  {description}\n---\n\n# {name}\n")
    return folder


def lifecycle(work):
    root = work / "dotfiles"
    home = work / "profile"
    store = work / "data/skill-router"
    shared = home / ".agents/skills"
    dirs = (home / ".claude/skills", home / ".config/opencode/skills")
    lock = home / ".agents/.skill-lock.json"
    top = {"git-land", "skill-router"}
    sources = {"skills": (), "skills-private": ()}
    public = root / "skills"
    special = fixture_skill(public, "grill-me", "Interview the author about a design.")
    fixture_skill(public, "git-land", "Land a branch.")
    fixture_skill(root / "skills-private", "team-notes", "Read local team notes.")
    private = fixture_skill(root / "skills-private", "team-review", "Review team changes.") / "SKILL.md"
    archive = fixture_skill(root / "archive/skills", "glab", "GitLab commands.")
    shutil.copytree(ROOT / "skills/skill-router", public / "skill-router")

    clean = work / "new-profile"
    installer.install(root, clean / "data/skill-router", clean, (clean / ".claude/skills",),
                      clean / ".agents/.skill-lock.json", sources=sources, top=top)
    assert {p.name for p in (clean / ".agents/skills").iterdir()} == top
    assert (clean / "data/skill-router/current/skills/team-notes/SKILL.md").is_file()

    def sync(*, reset=False, picks=None):
        installer.install(root, store, home, dirs, lock, reset, sources if picks is None else picks, top)

    # Simulate globally installed legacy packages and an independently owned user skill.
    fixture_skill(shared, "manual", "Personal workflow.")
    for name, folder in (("glab", archive), ("grill-me", special)):
        shutil.copytree(folder, shared / name)
        dirs[0].mkdir(parents=True, exist_ok=True)
        (dirs[0] / name).symlink_to(shared / name)
    legacy = {name: {"source": str(public)} for name in ("glab", "grill-me")}
    legacy["manual"] = {"source": "user/manual"}
    installer.write_json(lock, {"version": 3, "skills": legacy})
    sync()
    active = store / "current"
    generation = active.resolve()
    assert {p.name for p in shared.iterdir()} == top | {"manual"}
    assert {p.name for p in (active / "skills").iterdir()} == {"grill-me", "team-notes", "team-review"}
    assert all((directory / "git-land/SKILL.md").is_file() for directory in dirs)
    assert json.loads(lock.read_text())["skills"] == {"manual": legacy["manual"]}
    assert len(list((home / ".agents").glob("skill-router-backup-*/glab/SKILL.md"))) == 1
    sync()
    assert active.resolve() == generation

    # A private skill can move out of routing without a public installer entry.
    private.write_text(private.read_text().replace("description:", "metadata:\n  discovery: native\ndescription:"))
    sync()
    generation = active.resolve()
    assert (shared / "team-review/SKILL.md").samefile(active / "top-level/team-review/SKILL.md")
    assert {entry["name"] for entry in json.loads((active / "index.json").read_text())} == {"grill-me", "team-notes"}

    # Refresh, carry private content through a different checkout, and retire an old managed link.
    (root / "skills-private").rename(root / "absent-private")
    (special / "reference.md").write_text("Updated instructions.")
    top.remove("git-land")
    sync()
    assert (active / "skills/grill-me/reference.md").read_text() == "Updated instructions."
    assert (active / "skills/team-notes/SKILL.md").is_file()
    assert (shared / "team-review/SKILL.md").is_file()
    assert not (shared / "git-land").is_symlink() and (active / "skills/git-land/SKILL.md").is_file()
    assert (store / "previous").resolve() == generation

    # A partial source failure and an independent same-name native directory must leave the active install usable.
    generation = active.resolve()
    try:
        sync(picks={"skills": ("no-such-skill",)})
    except (RuntimeError, ValueError):
        pass
    else:
        raise AssertionError("Missing source selection was accepted")
    assert active.resolve() == generation and (shared / "skill-router/SKILL.md").is_file()
    collision = fixture_skill(shared, "grill-me", "Independent install.")
    try:
        sync()
    except ValueError as error:
        assert "Independent installation" in str(error)
    else:
        raise AssertionError("Unowned collision was overwritten")
    assert active.resolve() == generation and (collision / "SKILL.md").is_file()
    collision.rename(work / "saved-independent")
    sync(reset=True)
    assert active.resolve() != generation and (shared / "manual/SKILL.md").is_file()
    assert (active / "skills/team-notes/SKILL.md").is_file()


def catalog_eval(store):
    active = store / "current"
    index = json.loads((active / "index.json").read_text())
    entries = {s["name"]: s for s in index}
    helper = active / "top-level/skill-router/scripts/find.py"
    env = {**os.environ, "XDG_DATA_HOME": str(store.parent)}

    def lookup(*args):
        return json.loads(subprocess.check_output([sys.executable, helper, *args], env=env, cwd=store.parent))

    for name in entries:
        hits = lookup("--name", name)
        assert len(hits) == 1 and hits[0]["name"] == name, name
        assert Path(hits[0]["path"]).samefile(active / "skills" / name / "SKILL.md")
        if entries[name]["explicit_only"]:
            assert name not in {r["name"] for r in lookup(entries[name]["description"])}
    tasks = {
        "Stripe connected account verification requirements": "connect-required-verification-information",
        "organic search traffic dropped after migration": "seo-audit",
        "canonical URLs after website migration SEO": "seo-audit",
        "import existing SRT captions Remotion": "remotion-captions",
        "DataForSEO keyword cannibalization detector": "keyword-cannibalization-detector",
    }
    for query, expected in tasks.items():
        result = lookup(query)
        assert 1 <= len(result) <= 3 and result[0]["name"] == expected, (query, result)
        assert all(not entries[hit["name"]]["explicit_only"] for hit in result)
    assert not lookup("--name", "not-an-installed-skill")
    assert not lookup("how much flour is needed for banana bread")
    assert not lookup("--name", "glab") and not lookup("--name", "prototype")
    assert lookup("--name", "frontend-slides:frontend-slides")[0]["name"] == "frontend-slides"
    assert (active / "skills/remotion-captions/import-srt-captions.md").is_file()
    print(f"{len(entries)} exact names and paths, {len(tasks)} task queries, exclusions, aliases and relative resources passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalog", type=Path, help="also check a full Skill Router installation")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="router-eval-") as tmp, redirect_stdout(io.StringIO()):
        lifecycle(Path(tmp))
    print("Install, migration, repeat, refresh, failed refresh, collision, private carry-forward and scoped reset passed.")
    if args.catalog:
        catalog_eval(args.catalog.resolve())
