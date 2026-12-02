#!/usr/bin/env python3
"""
Validate intermezzo/viewmodels/facts.json before it reaches users.

Checks the same shape the iOS app decodes (FactData / Fact in
intermezzoWidget/FactModel.swift), plus pipeline rules:

  - schemaVersion is an int and not higher than SCHEMA_VERSION
  - every fact has the required fields with the right types
  - ids are unique, categoryIds exist, deliveredAt is ISO 8601 with a timezone
  - source URLs are https
  - sourceQuote (optional) is at most 300 characters, checkedAt (optional) is YYYY-MM-DD
  - deliveredAt may be empty: such a fact is visible at once and has no release day

With --base <old facts.json> (e.g. the version on main) it also checks that
`version` went up whenever categories/facts changed, and that no fact was removed.

Usage:
  python3 scripts/validate_facts.py [--base path/to/base.json] [path/to/facts.json]
Exit code 1 on any error. Python 3.9+, standard library only.
"""

import argparse
import json
import os
import re
import sys
from datetime import datetime
from typing import List

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_FILE = os.path.join(REPO_ROOT, "intermezzo", "viewmodels", "facts.json")

# Keep in sync with generate_facts.SCHEMA_VERSION and FactStore.supportedSchemaVersion.
SCHEMA_VERSION = 1

FACT_FIELDS = {
    "id": str,
    "categoryId": str,
    "topic": str,
    "fact": str,
    "deliveredAt": list,
    "count": int,
}
MAX_QUOTE_CHARS = 300
MAX_QUESTION_CHARS = 110
MIN_QUESTION_CHARS = 30
MIN_QUESTION_WORDS = 6
MAX_CHOICE_CHARS = 24


def image_errors(image) -> List[str]:
    """Photo of the day: a Wikimedia file with a credit and a reusable licence."""
    if not isinstance(image, dict):
        return ["image must be an object"]
    errors = []
    url = image.get("url")
    if not isinstance(url, str) or not re.match(r"https://[a-z.]*wikimedia\.org/", url):
        errors.append("image.url must be an https wikimedia.org URL")
    page = image.get("page")
    if not isinstance(page, str) or not page.startswith("https://"):
        errors.append("image.page must be an https URL")
    for key, limit in (("credit", 80), ("license", 40)):
        value = image.get(key)
        if not isinstance(value, str) or not value.strip() or len(value) > limit:
            errors.append(f"image.{key} must be a non-empty string of at most {limit} chars")
    lic = str(image.get("license", ""))
    if re.search(r"\bN[CD]\b", lic) or "non-free" in lic.lower():
        errors.append("image.license must allow reuse with changes (no NC/ND/non-free)")
    if "licenseUrl" in image and not str(image["licenseUrl"]).startswith("https://"):
        errors.append("image.licenseUrl must be an https URL")
    return errors


def quiz_errors(quiz) -> List[str]:
    """Rules for the "guess first" question. Keep in sync with Quiz.isValid (FactModel.swift)."""
    if not isinstance(quiz, dict):
        return ["quiz must be an object"]
    errors = []
    question = quiz.get("question")
    if not isinstance(question, str) or not MIN_QUESTION_CHARS <= len(question.strip()) <= MAX_QUESTION_CHARS \
            or not question.strip().endswith("?") or len(question.split()) < MIN_QUESTION_WORDS:
        errors.append(f"quiz.question must be {MIN_QUESTION_CHARS}-{MAX_QUESTION_CHARS} chars, "
                      f"at least {MIN_QUESTION_WORDS} words, and end with '?' (it is shown on its own)")
    choices = quiz.get("choices")
    if not isinstance(choices, list) or len(choices) != 3 or not all(isinstance(c, str) for c in choices):
        errors.append("quiz.choices must be exactly 3 strings")
    else:
        cleaned = [c.strip() for c in choices]
        if any(not 1 <= len(c) <= MAX_CHOICE_CHARS for c in cleaned):
            errors.append(f"quiz.choices must each be 1-{MAX_CHOICE_CHARS} chars")
        if any("." in c for c in cleaned):
            errors.append("quiz.choices must be short options, not sentences (no '.')")
        if len({c.lower() for c in cleaned}) != 3:
            errors.append("quiz.choices must be different")
    answer = quiz.get("answer")
    if not isinstance(answer, int) or isinstance(answer, bool) or not 0 <= answer <= 2:
        errors.append("quiz.answer must be 0, 1 or 2")
    return errors
CATEGORY_FIELDS = {"id": str, "name": str, "color": str, "description": str}


def validate(data: dict) -> List[str]:
    errors: List[str] = []

    schema = data.get("schemaVersion", 1)
    if not isinstance(schema, int) or schema > SCHEMA_VERSION:
        errors.append(f"schemaVersion {schema!r} is not an int <= {SCHEMA_VERSION}")
    if not isinstance(data.get("version"), int):
        errors.append("version must be an int")

    categories = data.get("categories")
    if not isinstance(categories, list) or not categories:
        errors.append("categories must be a non-empty list")
        categories = []
    category_ids = set()
    for i, cat in enumerate(categories):
        for key, typ in CATEGORY_FIELDS.items():
            if not isinstance(cat.get(key), typ):
                errors.append(f"categories[{i}].{key} must be {typ.__name__}")
        category_ids.add(cat.get("id"))

    facts = data.get("delivered")
    if not isinstance(facts, list):
        return errors + ["delivered must be a list"]

    seen = set()
    for i, fact in enumerate(facts):
        where = f"delivered[{i}] ({fact.get('id', '?')})"
        for key, typ in FACT_FIELDS.items():
            if not isinstance(fact.get(key), typ):
                errors.append(f"{where}.{key} must be {typ.__name__}")
        if fact.get("id") in seen:
            errors.append(f"{where}: duplicate id")
        seen.add(fact.get("id"))
        if fact.get("categoryId") not in category_ids:
            errors.append(f"{where}: unknown categoryId {fact.get('categoryId')!r}")
        if not str(fact.get("fact", "")).strip():
            errors.append(f"{where}: empty fact text")
        for value in fact.get("deliveredAt") or []:
            try:
                parsed = datetime.fromisoformat(value)
            except (TypeError, ValueError):
                errors.append(f"{where}: deliveredAt {value!r} is not ISO 8601")
                continue
            if parsed.tzinfo is None:
                errors.append(f"{where}: deliveredAt {value!r} has no timezone")
        if "sourceVerified" in fact and not isinstance(fact["sourceVerified"], bool):
            errors.append(f"{where}.sourceVerified must be a bool")
        if "sourceQuote" in fact:
            quote = fact["sourceQuote"]
            if not isinstance(quote, str) or not quote.strip() or len(quote) > MAX_QUOTE_CHARS:
                errors.append(f"{where}.sourceQuote must be a non-empty string of at most {MAX_QUOTE_CHARS} characters")
        if "quiz" in fact:
            errors += [f"{where}.{e}" for e in quiz_errors(fact["quiz"])]
        if "image" in fact:
            errors += [f"{where}.{e}" for e in image_errors(fact["image"])]
        if "imageChecked" in fact:
            ic = fact["imageChecked"]
            if not isinstance(ic, str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", ic):
                errors.append(f"{where}.imageChecked must be a YYYY-MM-DD date")
        if "quizAttempts" in fact:
            qa = fact["quizAttempts"]
            if not isinstance(qa, int) or isinstance(qa, bool) or not 0 <= qa <= 10:
                errors.append(f"{where}.quizAttempts must be an int 0-10")
        if "quizChecked" in fact:
            qc = fact["quizChecked"]
            if not isinstance(qc, str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", qc):
                errors.append(f"{where}.quizChecked must be a YYYY-MM-DD date")
        if "checkedAt" in fact:
            checked = fact["checkedAt"]
            if not isinstance(checked, str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", checked):
                errors.append(f"{where}.checkedAt must be a YYYY-MM-DD date")
        sources = fact.get("sources")
        if sources is not None:
            if not isinstance(sources, list):
                errors.append(f"{where}.sources must be a list")
            else:
                for j, src in enumerate(sources):
                    if not isinstance(src.get("url"), str) or not src["url"].startswith("https://"):
                        errors.append(f"{where}.sources[{j}].url must be an https URL")
                    if not isinstance(src.get("domain"), str):
                        errors.append(f"{where}.sources[{j}].domain must be a string")
    return errors


def compare(base: dict, data: dict) -> List[str]:
    errors: List[str] = []
    content_changed = any(base.get(k) != data.get(k) for k in ("categories", "delivered"))
    if content_changed and isinstance(base.get("version"), int) and isinstance(data.get("version"), int):
        if data["version"] <= base["version"]:
            errors.append(f"version must increase (base {base['version']}, now {data['version']}) "
                          "or the app will not download the change")
    new_ids = {f.get("id") for f in data.get("delivered", [])}
    removed = [f.get("id") for f in base.get("delivered", []) if f.get("id") not in new_ids]
    if removed:
        errors.append(f"facts removed compared to base: {', '.join(map(str, removed))}")
    return errors


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("file", nargs="?", default=DEFAULT_FILE)
    parser.add_argument("--base", help="facts.json to compare against (e.g. from main)")
    args = parser.parse_args()

    try:
        with open(args.file) as fh:
            data = json.load(fh)
    except (OSError, json.JSONDecodeError) as e:
        print(f"❌ {args.file}: {e}")
        sys.exit(1)

    errors = validate(data)
    if args.base:
        with open(args.base) as fh:
            errors += compare(json.load(fh), data)

    if errors:
        print(f"❌ {len(errors)} problem(s) in {args.file}:")
        for err in errors:
            print(f"  - {err}")
        sys.exit(1)
    print(f"✅ {args.file}: schemaVersion {data.get('schemaVersion', 1)}, "
          f"version {data['version']}, {len(data['delivered'])} facts")


if __name__ == "__main__":
    main()
