#!/usr/bin/env python3
"""
Intermezzo — Quiz backfill ("guess first")
==========================================
Adds a checked 3-option question to existing facts that don't have one yet.
Facts the app will show in the next UPCOMING_DAYS days go first, soonest first
(see `upcoming_ids`), then facts with a verified source quote. Every attempt sets `quizChecked`
(today) and increments `quizAttempts`; a fact is tried on up to 3 different days,
then stays in statement mode, unless the app shows it within SOON_DAYS days: those
keep being tried once a day until they have a question or reach MAX_SOON_ATTEMPTS. Fact text, sources and quotes are never changed.

Runs daily (facts.yml, mode `quiz`); does nothing once every fact was tried.

Environment variables: FACTS_PROVIDER / FACTS_API_KEY / FACTS_BASE_URL / FACTS_MODEL
(same as generate_facts.py), FACTS_SUMMARY, GITHUB_OUTPUT. Python 3.9+.
"""

import argparse
import os
import time
from datetime import date, timedelta
from typing import Dict, List, Optional, Tuple

import openai
from openai import OpenAI

import generate_facts as g

DEFAULT_LIMIT = 25  # up to 4 calls per fact (2 tries x write + check); the Worker cap is 120/day
UPCOMING_DAYS = 14  # how far ahead to look for the facts the app will show next
SOON_DAYS = 7  # facts shown this soon keep being tried every day, past MAX_QUIZ_ATTEMPTS
# ...but never past the validator's limit (validate_facts.py: quizAttempts 0-10). One more
# try would fail validation and drop the whole day's batch.
MAX_SOON_ATTEMPTS = 10

# Must match DailyPick.anchor in intermezzoWidget/DailyPick.swift.
CYCLE_ANCHOR = date(2026, 1, 1)


def _release_day(fact: dict) -> Optional[date]:
    days = []
    for stamp in fact.get("deliveredAt") or []:
        try:
            days.append(date.fromisoformat(str(stamp)[:10]))
        except ValueError:
            pass
    return min(days) if days else None


def upcoming_ids(facts: List[dict], today: str, days: int = UPCOMING_DAYS) -> Dict[str, int]:
    """Fact id -> first day offset (0 = today) on which the app shows it, for the
    next `days` days. Mirrors DailyPick.fact(for:in:): the released fact labelled
    with the day (lowest id), else a cycle over the released pool sorted by
    (release day, id), indexed by days since CYCLE_ANCHOR. It is a forecast: the
    app pins each day's pick, and facts added later can shift unpinned days."""
    start = date.fromisoformat(today)
    first: Dict[str, int] = {}
    for offset in range(days):
        day = start + timedelta(days=offset)
        pool = [f for f in facts if (_release_day(f) or date.min) <= day]
        if not pool:
            continue
        labelled = sorted(f["id"] for f in pool if _release_day(f) == day)
        if labelled:
            pick = labelled[0]
        else:
            ordered = sorted(pool, key=lambda f: (_release_day(f) or date.min, f["id"]))
            pick = ordered[(day - CYCLE_ANCHOR).days % len(ordered)]["id"]
        first.setdefault(pick, offset)
    return first


def _attempts(fact: dict) -> int:
    return int(fact.get("quizAttempts", 1 if fact.get("quizChecked") else 0))


def pick_facts(facts: List[dict], limit: int, today: Optional[str] = None,
               horizon_days: int = UPCOMING_DAYS) -> List[dict]:
    """Facts without a quiz that have attempts left and were not tried today.
    Facts shown in the next `horizon_days` days first (soonest first), then
    verified ones (with a quote), then the fewest attempts, in file order."""
    today = today or g.today_utc()
    soon = upcoming_ids(facts, today, horizon_days) if horizon_days > 0 else {}
    due = [f for f in facts
           if not f.get("quiz")
           and (_attempts(f) < g.MAX_QUIZ_ATTEMPTS
                or (soon.get(f["id"], SOON_DAYS) < SOON_DAYS and _attempts(f) < MAX_SOON_ATTEMPTS))
           and f.get("quizChecked") != today]
    due.sort(key=lambda f: (soon.get(f["id"], horizon_days),
                            0 if f.get("sourceQuote") else 1, int(f.get("quizAttempts", 0))))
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
