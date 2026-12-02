#!/usr/bin/env python3
"""
Intermezzo — Quiz backfill ("guess first")
==========================================
Adds a checked 3-option question to existing facts that don't have one yet.
Facts with a verified source quote go first. Every attempt sets `quizChecked`
(today) and increments `quizAttempts`; a fact is tried on up to 3 different days,
then stays in statement mode. Fact text, sources and quotes are never changed.

Runs daily (facts.yml, mode `quiz`); does nothing once every fact was tried.

Environment variables: FACTS_PROVIDER / FACTS_API_KEY / FACTS_BASE_URL / FACTS_MODEL
(same as generate_facts.py), FACTS_SUMMARY, GITHUB_OUTPUT. Python 3.9+.
"""

import argparse
import os
import time
from typing import List, Optional, Tuple

import openai
from openai import OpenAI

import generate_facts as g

DEFAULT_LIMIT = 25  # up to 4 calls per fact (2 tries x write + check); the Worker cap is 120/day


def pick_facts(facts: List[dict], limit: int, today: Optional[str] = None) -> List[dict]:
    """Facts without a quiz that have attempts left and were not tried today.
    Verified ones (with a quote) first, then the fewest attempts, in file order."""
    today = today or g.today_utc()
    due = [f for f in facts
           if not f.get("quiz")
           and int(f.get("quizAttempts", 1 if f.get("quizChecked") else 0)) < g.MAX_QUIZ_ATTEMPTS
           and f.get("quizChecked") != today]
    due.sort(key=lambda f: (0 if f.get("sourceQuote") else 1, int(f.get("quizAttempts", 0))))
    return due[:limit]


def write_summary(path: str, version: int, results: List[Tuple[dict, str]]) -> None:
    made = [f for f, _ in results if f.get("quiz")]
    lines = [f"## Quiz backfill: version {version}", "",
             f"{len(results)} facts tried, {len(made)} got a checked question. "
             "This PR is merged automatically once validation passes.", "",
             "| Fact | Question → answer | Note |", "|---|---|---|"]
    for f, note in results:
        q = f.get("quiz")
        qa = f"{q['question']} → **{q['choices'][q['answer']]}**" if q else "·"
        lines.append(f"| `{f['id']}` | {qa.replace('|', '/')} | {note.replace('|', '/')[:160]} |")
    with open(path, "w") as fh:
        fh.write("\n".join(lines) + "\n")


def main(argv: Optional[List[str]] = None) -> None:
    parser = argparse.ArgumentParser(description="Add checked quizzes to existing facts.")
    parser.add_argument("--limit", type=int, default=DEFAULT_LIMIT)
    args = parser.parse_args(argv)

    if not g.API_KEY:
        g.fail(f"No API key for provider {g.PROVIDER!r}. Set FACTS_API_KEY.")
    client = OpenAI(api_key=g.API_KEY, base_url=g.BASE_URL)
    data = g.load_facts()
    g.ensure_schema(data)
    todo = pick_facts(data["delivered"], args.limit)
    print(f"Writing quizzes for {len(todo)} fact(s) with {g.MODEL}\n")
    if not todo:
        g.set_output(new_count=0, version=data["version"])
        return

    results: List[Tuple[dict, str]] = []
    rate_limit_hits = 0
    for fact in todo:
        print(f"  [{fact['id']}]")
        try:
            note = g.attach_quiz(client, fact)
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
        except Exception as e:  # network trouble: leave the fact for the next run
            print(f"    ✗ {type(e).__name__}: {e}")
            continue
        results.append((fact, note))
        print(f"    {'✓ ' + fact['quiz']['question'] if fact.get('quiz') else '· ' + note}")

    if not results:
        g.set_output(new_count=0, version=data["version"])
        g.fail("No fact could be processed. Check the log above.")

    data["version"] += 1
    if os.environ.get("FACTS_SUMMARY"):
        write_summary(os.environ["FACTS_SUMMARY"], data["version"], results)
    g.save_facts(data)
    g.set_output(new_count=len(results), version=data["version"])
    made = sum(1 for f, _ in results if f.get("quiz"))
    print(f"\n✅ {len(results)} tried, {made} quizzes added. Version {data['version']}.")


if __name__ == "__main__":
    main()
