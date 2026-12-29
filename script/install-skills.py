#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["pyyaml==6.0.3"]
# ///
"""Build a complete skill catalog, then publish it and reconcile native discovery."""
import argparse
import contextlib
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import uuid
import zipfile
from concurrent.futures import ThreadPoolExecutor

import yaml

ROOT = Path(__file__).resolve().parents[1]
TOP_LEVEL = {
    "ai-tdd", "cenacle", "code-review", "code-review-fix", "gh-issues", "gh-prs", "git-land",
    "humanizer", "netdata", "orchestrate", "pr-comment", "prototype", "security-review", "skill-router",
    "write-go", "write-rust", "writing-clearly-and-concisely",
}
# An empty selection installs the collection, including newly published skills.
SOURCES = {
    "dataforseo": (),
    "skills": (), "skills-private": (),
    "DavidNix/cenacle": ("cenacle",),
    "DavidNix/nixpowers": (), "emilkowalski/skills": (), "https://docs.stripe.com": (),
    "anthropics/skills": ("skill-creator", "pdf", "xlsx", "docx"),
    "obra/the-elements-of-style": ("writing-clearly-and-concisely",),
    "blader/humanizer": (), "zarazhangrui/frontend-slides": ("frontend-slides",),
    "vercel-labs/agent-skills": ("web-design-guidelines",),
    "GoogleChrome/modern-web-guidance": ("modern-web-guidance",),
    "Leonxlnx/taste-skill": ("design-taste-frontend",),
    "nextlevelbuilder/ui-ux-pro-max-skill": ("ui-ux-pro-max",),
    "cloudflare/security-audit-skill": ("security-audit",),
    "coreyhaines31/marketingskills": (),
    "remotion-dev/skills": (),
    "typefully/agent-skills": (),
}


def write_json(path, value):
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as f:
        json.dump(value, f, indent=2, sort_keys=True, ensure_ascii=False)
        f.write("\n")
    os.replace(f.name, path)


def metadata(folder):
    text = (folder / "SKILL.md").read_text(encoding="utf-8-sig")
    match = re.match(r"\A---[^\S\n]*\n(.*?)^---[^\S\n]*$", text, re.MULTILINE | re.DOTALL)
    if not match:
        raise ValueError(f"Missing YAML frontmatter in {folder}/SKILL.md")
    front = yaml.safe_load(match[1])
    if not isinstance(front, dict) or not all(isinstance(front.get(k), str) and front[k].strip() for k in ("name", "description")):
        raise ValueError(f"Invalid skill name or description in {folder}/SKILL.md")
    return front


def content_hash(folder):
    """Match the Vercel project lock's computedHash for installed package files."""
    digest = hashlib.sha256()
    for p in sorted(folder.rglob("*"), key=lambda path: path.relative_to(folder).as_posix()):
        rel = p.relative_to(folder)
        if set(rel.parts) & {".git", "__pycache__", "__pypackages__", "metadata.json"}:
            continue
        if p.is_symlink():
            raise ValueError(f"Unexpected symlink inside installed package: {p}")
        if p.is_file():
            data = p.read_bytes()
            if b"\0" not in data:
                data = data.replace(b"\r\n", b"\n")
            digest.update(rel.as_posix().encode() + b"\0" + str(len(data)).encode() + b"\0" + data)
    return digest.hexdigest()


# https://dataforseo.com/templates/ai-skills/ publishes standalone ZIPs.
DATAFORSEO_ARCHIVES = {
    "ai-keyword-search-volume-analyzer.zip": "adcb420b2bf000a4ea3b47a05204df7c8650ae937a31c3ce3d265b9a7d6e946d",
    "ai-visibility-report-bbPahw.zip": "6ca59022637b10e39a6a8d0d9aa72ffaf8957aaccb682ad0d86a792a1182ff69",
    "competitor-backlink-gap-GWeic2.zip": "9cf54891fc709c070c9b2d26a963dff1873b3f52609ed00af8967d1ea5483280",
    "content-plan-builder-uHfIRk.zip": "769613dbc5f9bf197f2ee4dfd5d24d4ba4900e47d541e8e301d897a68b229746",
    "google-ai-overview-keyword-finder.zip": "69f1373c688db58d14940f23447797ec8044b395f398fa9aa1bb860dc3dee4ca",
    "keyword-cannibalization-detector.zip": "473b1b8a2bd9a32af655eb3b9e4d48970fcee1ad8bbc98b222af25c4d59f2beb",
    "ppc-keyword-gap-bSwECq.zip": "0f585e3d57cca3e60b9bad71242241c3893dfb2a0792561a796ca0b38c1dd465",
    "seo-portfolio-audit-tFWW2d.zip": "c6b0e58b91a02bc2c5bfeef63c1ef0ccd9628f4976a129744ec97735d94009ae",
    "seo-visibility-report-rqcPUx.zip": "14be26457f80bfd0636057ec7dfd468a099cff7ce614158b1e42deb4c60ec03a",
}


def fetch_dataforseo(project):
    packages = []
    for filename, digest in DATAFORSEO_ARCHIVES.items():
        url = f"https://dataforseo.com/templates/wp-content/uploads/dfs-downloads/{filename}"
        archive = project / filename
        subprocess.run(["curl", "-fsS", "--max-time", "60", "--retry", "2", "-o", str(archive), url], check=True)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != digest:
            raise ValueError(f"DataForSEO checksum mismatch: {filename}")
        with zipfile.ZipFile(archive) as bundle:
            roots = {member.split("/")[0] for member in bundle.namelist()}
            if len(roots) != 1 or not re.fullmatch(r"[a-z0-9][a-z0-9-]*", name := roots.pop()):
                raise ValueError(f"Invalid DataForSEO package: {filename}")
            if any(".." in Path(member).parts for member in bundle.namelist()):
                raise ValueError(f"Unsafe archive path in {filename}")
            bundle.extractall(project)
        folder = project / name
        front = metadata(folder)
        if front["name"] != name:
            raise ValueError(f"Unexpected skill name in {filename}")
        packages.append((folder, front, {"source": url, "sha256": digest, "computedHash": content_hash(folder)}))
    return packages


def fetch(source, selection, project, root):
    project.mkdir()
    print(f"Staging {source}", flush=True)
    if source == "dataforseo":
        return fetch_dataforseo(project)
    origin = str(root / source) if source in ("skills", "skills-private") else source
    env = {**os.environ, "DISABLE_TELEMETRY": "1", "XDG_STATE_HOME": str(project / ".state")}

    def add(names, *extra):
        cmd = ["npx", "--yes", "skills@1.10.1", "add", origin, "--skill", *names, *extra, "-a", "opencode", "-y"]
        result = subprocess.run(cmd, cwd=project, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if result.returncode:
            raise RuntimeError(f"Fetching {source} failed:\n{result.stdout[-3000:]}")

    add(selection or ["*"])
    if source == "emilkowalski/skills":
        add(["prototype"], "--rename", "emil-prototype")
    records = json.loads((project / "skills-lock.json").read_text())["skills"]
    expected = set(selection)
    if source in ("skills", "skills-private") and not selection:
        expected = {metadata(p.parent)["name"] for p in (root / source).glob("*/SKILL.md")}
    if not records or expected - records.keys():
        raise ValueError(f"Incomplete install from {source}")
    packages = []
    for folder in sorted((project / ".agents/skills").iterdir()):
        name = folder.name
        if not re.fullmatch(r"[a-z0-9][a-z0-9._-]*", name) or folder.is_symlink():
            raise ValueError(f"Unexpected package directory: {folder}")
        front = metadata(folder)
        lock = records.pop(front["name"])
        if not lock.get("computedHash") or content_hash(folder) != lock["computedHash"]:
            raise ValueError(f"Incomplete package from {source}: {name}")
        if source == "emilkowalski/skills" and name == "prototype":
            continue
        if source in ("skills", "skills-private"):
            lock["source"] = source
        packages.append((folder, front, lock))
    if records:
        raise ValueError(f"Missing packages from {source}: {', '.join(records)}")
    return packages


def build(root, release, old, previous, sources=SOURCES, top=TOP_LEVEL):
    for placement in ("top-level", "skills"):
        (release / placement).mkdir()
    manifest = {}
    index = []
    selection = dict(sources)
    if "skills-private" in selection and not (root / "skills-private").is_dir():
        del selection["skills-private"]
        # A worktree can omit the gitignored source entirely.
        for name, entry in previous.items():
            if entry["source"] == "skills-private":
                path = Path(entry["placement"]) / name
                shutil.copytree(old / path, release / path)
                manifest[name] = entry
    elif "skills-private" in selection and not any((root / "skills-private").glob("*/SKILL.md")):
        del selection["skills-private"]

    with tempfile.TemporaryDirectory(dir=release.parent, prefix=".sources-") as staging, ThreadPoolExecutor(max_workers=4) as pool:
        jobs = {src: pool.submit(fetch, src, names, Path(staging) / str(i), root)
                for i, (src, names) in enumerate(selection.items())}
        for source, job in jobs.items():
            for folder, front, lock in job.result():
                name = folder.name
                # Both marketing packs ship this ID. The old installer selected Corey's copy.
                if (source, name) == ("DavidNix/nixpowers", "customer-research"):
                    continue
                if name in manifest:
                    raise ValueError(f"Duplicate skill {name} from {source} and {manifest[name]['source']}")
                # Private skills can opt into native discovery without publishing their names.
                meta = front.get("metadata")
                native = source == "skills-private" and isinstance(meta, dict) and meta.get("discovery") == "native"
                placement = "top-level" if name in top or native else "skills"
                folder.rename(release / placement / name)
                manifest[name] = {"source": source, "placement": placement, "lock": lock}
    if top - manifest.keys():
        raise ValueError(f"Missing top-level skills: {', '.join(sorted(top - manifest.keys()))}")
    for name, entry in sorted(manifest.items()):
        if entry["placement"] == "skills":
            front = metadata(release / "skills" / name)
            index.append({
                "name": name, "title": front["name"], "description": " ".join(front["description"].split()),
                "source": entry["source"], "explicit_only": front.get("disable-model-invocation") is True,
            })
    write_json(release / "manifest.json", manifest)
    write_json(release / "index.json", index)
    return manifest


def local_origins(root):
    # Installations made from the main checkout and its worktrees have the same owner.
    trees = subprocess.run(["git", "-C", root, "worktree", "list", "--porcelain"], capture_output=True, text=True)
    roots = {root, *(Path(line[9:]) for line in trees.stdout.splitlines() if line.startswith("worktree "))}
    return {str(r / kind): kind for r in roots for kind in ("skills", "skills-private")}


def link_target(path):
    return Path(os.path.abspath(path.parent / os.readlink(path))) if path.is_symlink() else None


def native_changes(root, store, home, agent_dirs, manifest, previous, legacy):
    shared = home / ".agents/skills"
    current = store / "current/top-level"
    known = local_origins(root)
    archived = {p.parent.name: p.parent for p in (root / "archive/skills").glob("*/SKILL.md")}
    # Literal targets also identify orphaned links on a retry after interruption.
    ours = {p.name for p in shared.iterdir() if link_target(p) == current / p.name}
    retire, moves, links, removals = set(), [], [], []
    for name in sorted(set(manifest) | set(previous) | ours | (archived.keys() & legacy.keys())):
        entry = manifest.get(name) or previous.get(name)
        old_source = legacy.get(name, {}).get("source")
        old_source = known.get(old_source, old_source)
        if old_source == "docs.stripe.com":
            old_source = "https://docs.stripe.com"
        owned = bool(old_source and old_source == (entry["source"] if entry else "skills"))
        slot = shared / name
        target = link_target(slot)
        wanted = manifest.get(name, {}).get("placement") == "top-level"
        if owned:
            retire.add(name)
        elif not entry and name not in ours:
            continue
        if target is None and slot.exists():
            # The old installer renamed Emil's copy by hand, outside the CLI lock.
            alias = name == "emil-prototype" and not old_source and entry and entry["source"] == "emilkowalski/skills"
            if not slot.is_dir() or not (owned or (alias and content_hash(slot) == entry["lock"]["computedHash"])):
                raise ValueError(f"Independent installation at {slot}. Resolve the name collision before installing.")
            original_hash = content_hash(slot)
            if name in archived and not entry and original_hash != content_hash(archived[name]):
                raise ValueError(f"Edited archived skill at {slot}. Save your edits before retiring it.")
            if entry and original_hash != entry["lock"]["computedHash"]:
                print(f"Preserving the previous contents of {slot} in the migration backup.", flush=True)
            moves.append(slot)
        elif target and target != current / name:
            raise ValueError(f"Independent symlink at {slot} points to {target}")
        if wanted and target != current / name:
            links.append((slot, current / name))
        elif target and not wanted:
            removals.append(slot)
        for directory in agent_dirs:
            path = directory / name
            target = link_target(path)
            if (target and target != slot) or (not target and path.exists()):
                raise ValueError(f"Independent installation at {path}. Resolve the name collision before installing.")
            if wanted and not target:
                links.append((path, slot))
            elif target and not wanted:
                removals.append(path)
    return retire, moves, links, removals


def point(link, target):
    temporary = link.with_name(f".{link.name}-{uuid.uuid4().hex}")
    temporary.symlink_to(target)
    os.replace(temporary, link)


def generation(pointer):
    if not pointer.exists() and not pointer.is_symlink():
        return None
    dest = link_target(pointer)
    if dest is None or dest.parent != pointer.parent or not dest.name.startswith("generation-") or not (dest / "manifest.json").is_file():
        raise ValueError(f"Unrecognized router generation at {pointer}")
    return dest


@contextlib.contextmanager
def global_lock(path):
    # Vercel's CLI uses an exclusive .lock file around read/modify/write.
    marker = path.with_name(path.name + ".lock")
    deadline = time.monotonic() + 10
    while True:
        try:
            marker.touch(exist_ok=False)
            break
        except FileExistsError:
            try:
                if time.time() - marker.stat().st_mtime > 5:
                    marker.unlink(missing_ok=True)
                    continue
            except FileNotFoundError:
                continue
            if time.monotonic() >= deadline:
                raise RuntimeError(f"Another skills install holds {marker}")
            time.sleep(0.1)
    try:
        yield
    finally:
        marker.unlink(missing_ok=True)


def install(root, store, home, agent_dirs, lock_path, reset=False, sources=SOURCES, top=TOP_LEVEL):
    if any(store.resolve().is_relative_to(folder.resolve()) for folder in (home / ".agents/skills", *agent_dirs)):
        raise ValueError(f"The catalog must be outside skill discovery directories: {store}")
    store.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (store / ".install.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        active = store / "current"
        old = generation(active)
        previous = json.loads((old / "manifest.json").read_text()) if old else {}
        if old:
            for name, entry in previous.items():
                if content_hash(old / entry["placement"] / name) != entry["lock"]["computedHash"]:
                    raise ValueError(f"Edited installed skill {name}. Save the changes in its source before refreshing.")
        release = Path(tempfile.mkdtemp(prefix="generation-", dir=store))
        try:
            manifest = build(root, release, old, previous, sources, top)
            changed = reset or previous != manifest or not old or (old / "index.json").read_bytes() != (release / "index.json").read_bytes()
            (home / ".agents/skills").mkdir(parents=True, exist_ok=True)
            for directory in agent_dirs:
                directory.mkdir(parents=True, exist_ok=True)
            lock_path.parent.mkdir(parents=True, exist_ok=True)
            original_lock = lock_path.read_bytes() if lock_path.exists() else None
            legacy = json.loads(original_lock) if original_lock is not None else {"version": 3, "skills": {}}
            legacy_skills = legacy.get("skills")
            if not isinstance(legacy_skills, dict):
                raise ValueError(f"Invalid skills lock at {lock_path}")
            retire, moves, links, removals = native_changes(root, store, home, agent_dirs, manifest, previous, legacy_skills)
            with global_lock(lock_path), contextlib.ExitStack() as rollback:
                if (lock_path.read_bytes() if lock_path.exists() else None) != original_lock:
                    raise RuntimeError("The global skills lock changed during staging. Retry the install.")
                backup = None
                if moves:
                    backup = Path(tempfile.mkdtemp(prefix="skill-router-backup-", dir=home / ".agents"))
                    write_json(backup / "global-lock.json", legacy)
                    print(f"Preserving original global packages in {backup}", flush=True)
                if changed:
                    point(active, release)
                    if old:
                        rollback.callback(point, active, old)
                    else:
                        rollback.callback(active.unlink)
                for path in moves:
                    destination = backup / path.name
                    path.rename(destination)
                    rollback.callback(destination.rename, path)
                for path, target in links:
                    path.symlink_to(os.path.relpath(target, path.parent))
                    rollback.callback(path.unlink)
                for path in removals:
                    original = os.readlink(path)
                    path.unlink()
                    rollback.callback(path.symlink_to, original)
                if retire:
                    for name in retire:
                        del legacy_skills[name]
                    write_json(lock_path, legacy)
                rollback.pop_all()
            if changed and old:
                older = generation(store / "previous")
                point(store / "previous", old)
                if older and older != old:
                    shutil.rmtree(older)
            native_count = sum(entry["placement"] == "top-level" for entry in manifest.values())
            print(f"{native_count} top-level skills, {len(manifest) - native_count} routed. Catalog: {active / 'index.json'}")
        finally:
            if link_target(active) != release:
                shutil.rmtree(release)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reset", action="store_true", help="rebuild the managed generation even if identical")
    args = parser.parse_args()
    home = Path.home()
    store = Path(os.environ.get("XDG_DATA_HOME") or home / ".local/share") / "skill-router"
    config = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    claude = Path(os.environ.get("CLAUDE_CONFIG_DIR") or home / ".claude")
    state = os.environ.get("XDG_STATE_HOME")
    lock_path = (Path(state) / "skills" if state else home / ".agents") / ".skill-lock.json"
    try:
        install(ROOT, store.absolute(), home, (claude / "skills", config / "opencode/skills"), lock_path, args.reset)
    except (ValueError, KeyError, OSError, RuntimeError, yaml.YAMLError) as error:
        sys.exit(f"Skill installation failed: {error}")


if __name__ == "__main__":
    main()
