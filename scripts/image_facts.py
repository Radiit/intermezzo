#!/usr/bin/env python3
"""
Intermezzo — photo backfill
===========================
Adds a freely licensed photo (see images.py) to facts that were never checked
for one. Every fact it tries gets `imageChecked` (today), photo or not, so it
is not retried every day. No AI calls: free and safe to run daily.

Environment: FACTS_SUMMARY, GITHUB_OUTPUT (both optional). Python 3.9+.
"""

import argparse
import os
import time
from typing import List, Optional, Tuple

import generate_facts as g
import images

DEFAULT_LIMIT = 200
PAUSE = 0.2  # seconds between facts, to be gentle with Wikimedia


def pick_facts(facts: List[dict], limit: int) -> List[dict]:
    return [f for f in facts if not f.get("imageChecked")][:limit]


def write_summary(path: str, version: int, results: List[Tuple[dict, str]]) -> None:
    found = [f for f, _ in results if f.get("image")]
    lines = [f"## Photo backfill: version {version}", "",
             f"{len(results)} facts checked, {len(found)} got a freely licensed photo. "
             "This PR is merged automatically once validation passes.", "",
             "| Fact | Photo | Licence | Note |", "|---|---|---|---|"]
    for f, note in results:
        img = f.get("image")
        cell = f"[{img['credit']}]({img['page']})" if img else "·"
        lic = img["license"] if img else ""
        lines.append(f"| `{f['id']}` | {cell.replace('|', '/')} | {lic} | {note.replace('|', '/')[:140]} |")
    with open(path, "w") as fh:
        fh.write("\n".join(lines) + "\n")


def main(argv: Optional[List[str]] = None) -> None:
    parser = argparse.ArgumentParser(description="Add freely licensed photos to facts.")
    parser.add_argument("--limit", type=int, default=DEFAULT_LIMIT)
    args = parser.parse_args(argv)

    data = g.load_facts()
    g.ensure_schema(data)
    todo = pick_facts(data["delivered"], args.limit)
    print(f"Looking for photos for {len(todo)} fact(s)\n")
    if not todo:
        g.set_output(new_count=0, version=data["version"])
        return

    results: List[Tuple[dict, str]] = []
    for fact in todo:
        image, note = images.find_image(fact)
        if image:
            fact["image"] = image
        fact["imageChecked"] = g.today_utc()
        results.append((fact, note))
        print(f"  {'✓' if image else '·'} {fact['id']}: {image['license'] + ' · ' + image['credit'] if image else note}")
        time.sleep(PAUSE)

    data["version"] += 1
    if os.environ.get("FACTS_SUMMARY"):
        write_summary(os.environ["FACTS_SUMMARY"], data["version"], results)
    g.save_facts(data)
    g.set_output(new_count=len(results), version=data["version"])
    print(f"\n✅ {len(results)} checked, {sum(1 for f, _ in results if f.get('image'))} photos. Version {data['version']}.")


if __name__ == "__main__":
    main()
