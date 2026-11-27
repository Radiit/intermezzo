#!/usr/bin/env python3
"""
Intermezzo — Source re-check
============================
Re-runs the source fact-check on facts that were never checked (or were last
checked long ago) and records the evidence:

  sourceVerified  true / false
  sourceQuote     the verbatim line from the source (only when verified)
  checkedAt       UTC date of the check

It never deletes or rewrites a fact's text. Facts that fail are listed in the
PR summary so a person can decide to keep the warning badge or pull the fact
(move it to `removed`). Runs on a monthly schedule and on demand.

Environment variables:
  GITHUB_TOKEN   — required (GitHub Models); locally: GITHUB_TOKEN=$(gh auth token)
  FACTS_SUMMARY  — optional path for a Markdown summary
  GITHUB_OUTPUT  — set by GitHub Actions; receives new_count and version

Python 3.9+.
"""

import argparse
import os
import sys
import time
from datetime import datetime, timedelta, timezone
from typing import List, Optional, Tuple

import openai
from openai import OpenAI

import generate_facts as g

STALE_AFTER_DAYS = 90
DEFAULT_LIMIT = 40


def needs_check(fact: dict, today: datetime) -> bool:
    checked = fact.get("checkedAt")
    if not checked:
        return True
    try:
        when = datetime.strptime(checked, "%Y-%m-%d").replace(tzinfo=timezone.utc)
    except ValueError:
        return True
    return today - when > timedelta(days=STALE_AFTER_DAYS)


def pick_facts(facts: List[dict], limit: int, today: datetime) -> List[dict]:
    """Oldest check first; never-checked facts come before everything else."""
    due = [f for f in facts if needs_check(f, today)]
    due.sort(key=lambda f: f.get("checkedAt") or "")
    return due[:limit]


def apply_result(fact: dict, verified: bool, note: str, today_str: str) -> None:
    fact["sourceVerified"] = verified
    fact["checkedAt"] = today_str
    if verified:
        fact["sourceQuote"] = g.trim_quote(note)
    else:
        fact.pop("sourceQuote", None)


def write_summary(path: str, version: int, results: List[Tuple[dict, bool, str]]) -> None:
    failed = [(f, note) for f, ok, note in results if not ok]
    lines = [
        f"## Source re-check: version {version}",
        "",
        f"{len(results)} facts checked, {len(results) - len(failed)} verified, {len(failed)} not verified.",
        "This PR is merged automatically once validation passes. Facts that failed keep their text and show a warning in the app.",
    ]
    if failed:
        lines += ["", "| Fact | Reason |", "|---|---|"]
        lines += [f"| `{f['id']}` | {note.replace('|', '/')[:200]} |" for f, note in failed]
    with open(path, "w") as fh:
        fh.write("\n".join(lines) + "\n")


def main(argv: Optional[List[str]] = None) -> None:
    parser = argparse.ArgumentParser(description="Re-check fact sources.")
    parser.add_argument("--limit", type=int, default=DEFAULT_LIMIT)
    args = parser.parse_args(argv)

    if not g.GITHUB_TOKEN:
        g.fail("GITHUB_TOKEN not set. Locally: export GITHUB_TOKEN=$(gh auth token)")

    client = OpenAI(api_key=g.GITHUB_TOKEN, base_url=g.MODELS_BASE_URL)
    data = g.load_facts()
    g.ensure_schema(data)
    now = datetime.now(timezone.utc)
    todo = pick_facts(data["delivered"], args.limit, now)
    print(f"Re-checking {len(todo)} fact(s) with {g.MODEL}\n")
    if not todo:
        g.set_output(new_count=0, version=data["version"])
        return

    results: List[Tuple[dict, bool, str]] = []
    rate_limit_hits = 0
    for fact in todo:
        print(f"  [{fact['id']}]")
        try:
            verified, note = g.fact_check(client, fact)
        except openai.RateLimitError as e:
            rate_limit_hits += 1
            print(f"    ✗ rate limited ({rate_limit_hits}/{g.MAX_RATE_LIMIT_HITS}): {e}")
            if rate_limit_hits >= g.MAX_RATE_LIMIT_HITS:
                break
            time.sleep(g.RATE_LIMIT_WAIT)
            continue
        except openai.APIStatusError as e:
            if e.status_code in g.FATAL_STATUS:
                g.set_output(new_count=0, version=data["version"])
                g.fail(f"Model API returned {e.status_code} for {g.MODEL}, stopping: {e}")
            print(f"    ✗ APIStatusError {e.status_code}: {e}")
            continue
        except Exception as e:  # network or JSON problems: skip this fact, try the next
            print(f"    ✗ {type(e).__name__}: {e}")
            continue
        apply_result(fact, verified, note, g.today_utc())
        results.append((fact, verified, note))
        print(f"    {'✓' if verified else '✗ ' + note}")

    if not results:
        g.set_output(new_count=0, version=data["version"])
        g.fail("No facts could be checked. Check the log above.")

    data["version"] += 1
    summary_path = os.environ.get("FACTS_SUMMARY")
    if summary_path:
        write_summary(summary_path, data["version"], results)
    g.save_facts(data)
    g.set_output(new_count=len(results), version=data["version"])
    ok = sum(1 for _, v, _ in results if v)
    print(f"\n✅ {len(results)} checked, {ok} verified. Version {data['version']}.")


if __name__ == "__main__":
    main()
