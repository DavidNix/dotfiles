#!/usr/bin/env python3
"""Search installed skill metadata. Only the selected skill body needs to be read."""

import argparse
import json
import math
import os
import re
from collections import Counter
from pathlib import Path

STOP_WORDS = frozenset("""
    about after all an and any are as at be before by can could do does for from give help how
    in into is it its me much my need needed of on or our should some than that the their them
    there these they this those to use using want we what when where which will with would you your
""".split())


def words(text):
    tokens = set(re.findall(r"[^\W_]+", text.casefold())) - STOP_WORDS
    return {word[:-1] if len(word) >= 4 and word.endswith("s") and not word.endswith(("ss", "us", "is")) else word
            for word in tokens if len(word) > 1}


def search(query, entries, exact=False):
    label = query.strip().casefold().lstrip("/@$")
    for entry in entries:
        name = entry["name"]
        if label in {name, entry["title"].casefold(), f"{name}:{name}"}:
            return [entry]
    if exact:
        return []

    terms = words(label)
    candidates = []
    frequency = Counter()
    for entry in entries:
        if entry["explicit_only"]:
            continue
        # Product/source terms can identify skills with terse descriptions.
        fields = [words(entry[key]) for key in ("name", "description", "source")]
        matches = terms.intersection(set.union(*fields))
        frequency.update(matches)
        # A single word buried in a description is weak evidence for a multiword task.
        if matches and (len(terms) == 1 or len(matches) >= 2 or matches & fields[0]):
            candidates.append((entry, fields, matches))

    ranked = []
    for entry, (name, description, source), matches in candidates:
        score = 0.0
        for term in matches:
            rarity = math.log((len(entries) + 1) / (frequency[term] + 1))
            score += rarity * (4 * (term in name) + (term in description) + 0.5 * (term in source))
        # A lone name match can outweigh several more specific description terms.
        if len(matches) == 1 and len(terms) > 1:
            score *= 0.5
        if score > 0:
            ranked.append((score, entry))
    return [entry for _, entry in sorted(ranked, key=lambda pair: (-pair[0], pair[1]["name"]))[:3]]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--name", action="store_true", help="require an exact skill name")
    parser.add_argument("query", nargs="+")
    args = parser.parse_args()
    data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    current = data.absolute() / "skill-router/current"
    try:
        entries = json.loads((current / "index.json").read_text())
    except FileNotFoundError:
        parser.exit(1, "Skill Router is not installed. Run agent-init --skills-only.\n")
    results = []
    for entry in search(" ".join(args.query), entries, args.name):
        summary = entry["description"]
        if len(summary) > 200:
            summary = summary[:197].rsplit(" ", 1)[0] + "…"
        results.append({
            "name": entry["name"],
            "description": summary,
            "path": str(current / "skills" / entry["name"] / "SKILL.md"),
        })
    print(json.dumps(results, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
