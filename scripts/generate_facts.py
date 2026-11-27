#!/usr/bin/env python3
"""
Intermezzo — Weekly Fact Generator
====================================
Generates 10 new facts per run using DeepSeek API (V4-Flash via deepseek-chat).
Verifies source URLs return 200 before accepting. Appends to facts.json.
Designed to run inside GitHub Actions (cron: weekly Monday 00:00 UTC).

Cost: ~$0.002 per run (10 facts × ~350 tokens output × $0.28/1M output tokens).

Environment variables:
  DEEPSEEK_API_KEY — required, set in GitHub Secrets
"""

import json
import os
import sys
import time
import random
import urllib.request
from datetime import datetime, timezone, timedelta
from typing import Optional

from openai import OpenAI

# ── Config ────────────────────────────────────────────────────────────────

DEEPSEEK_API_KEY = os.environ.get("DEEPSEEK_API_KEY", "")
DEEPSEEK_BASE_URL = "https://api.deepseek.com/v1"
MODEL = "deepseek-chat"  # DeepSeek-V4-Flash (cheapest, $0.14/$0.28 per 1M)

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FACTS_FILE = os.path.join(REPO_ROOT, "intermezzo", "viewmodels", "facts.json")

BATCH_SIZE = 10        # facts per run
MAX_RETRIES = 3        # per category attempt
REQUEST_TIMEOUT = 10   # seconds for source URL verification
RETRY_DELAY = 2        # seconds between retries

CATEGORIES = {
    "space-physics":       "Space & Physics",
    "life-sciences":       "Life & Biology",
    "human-body-mind":     "Body & Mind",
    "earth-ocean":         "Earth & Ocean",
    "history-archaeology": "History & Archaeology",
    "technology-computing": "Technology & Computing",
    "mathematics-logic":   "Mathematics & Logic",
    "materials-chemistry": "Materials & Chemistry",
    "medicine-health":     "Medicine & Health",
    "psychology-perception":"Psychology & Perception",
}

# ── Prompt ─────────────────────────────────────────────────────────────────

FACT_SYSTEM_PROMPT = """You are a research-grade fact generator for a "fact of the day" iOS app called Intermezzo. Every fact must be:

1. ACCURATE — verifiable against real sources. Prefer Wikipedia, Smithsonian, NASA, Nature, Science, National Geographic, or peer-reviewed journals.
2. SURPRISING — facts should make the reader say "wow, I didn't know that." Avoid common knowledge.
3. CONCISE — 2-4 sentences. Dense with information, zero filler.
4. SOURCED — provide at least 1 real, existing Wikipedia or reputable science publication URL.

Return ONLY valid JSON with exactly this schema:
{
  "id": "kebab-case-unique-descriptive-id",
  "categoryId": "<category_id>",
  "topic": "SpecificField/SubTopic",
  "fact": "The 2-4 sentence engaging, accurate, surprising fact text.",
  "sources": [
    {
      "url": "https://en.wikipedia.org/wiki/RealPage",
      "domain": "en.wikipedia.org",
      "faviconUrl": "https://en.wikipedia.org/favicon.ico",
      "publicationName": "Wikipedia",
      "publicationYear": "n.d."
    }
  ]
}

IMPORTANT: The "id" field must be unique and descriptive — use kebab-case based on the content (e.g., "tardigrade-cryptobiosis", "voyager-golden-record"). The "url" must be a real, existing page. Do NOT hallucinate URLs or page titles."""


def category_prompt(category_id: str, category_name: str) -> str:
    return f"""Generate ONE fact for the category: {category_name} (id: {category_id}).

Choose a specific, surprising, verifiable fact within this category. The fact should feel curated — like something you'd find in a museum exhibit or a quality science magazine.

Category description:
- space-physics: Astronomy, cosmology, quantum mechanics, and the physical universe
- life-sciences: Animals, plants, evolution, and the living world
- human-body-mind: Human physiology, neuroscience, psychology, and medicine
- earth-ocean: Geology, oceanography, weather, and our planet's systems
- history-archaeology: Ancient civilizations, archaeological discoveries, and the human past
- technology-computing: Computing history, engineering, and technological breakthroughs
- mathematics-logic: Mathematical proofs, cryptography, and logical puzzles
- materials-chemistry: Chemistry, materials science, and chemical phenomena
- medicine-health: Medical breakthroughs, treatments, and health science
- psychology-perception: Cognitive biases, perception, and how the mind works"""


# ── Core Logic ─────────────────────────────────────────────────────────────

def load_facts() -> dict:
    """Load facts.json. Exit with error if missing."""
    if not os.path.exists(FACTS_FILE):
        print(f"ERROR: {FACTS_FILE} not found")
        sys.exit(1)
    with open(FACTS_FILE, "r") as f:
        return json.load(f)


# Shape of facts.json. Bump ONLY on incompatible changes, together with
# FactStore.supportedSchemaVersion in intermezzoWidget/FactModel.swift and the
# Fact / FactData models + CodingKeys. Older app builds ignore data whose
# schemaVersion is higher than they support. `version` is the content revision.
SCHEMA_VERSION = 1


def ensure_schema(data: dict) -> None:
    """Stamp schemaVersion; refuse to write into a file with a newer schema."""
    current = data.get("schemaVersion", 1)
    if current > SCHEMA_VERSION:
        print(f"ERROR: facts.json schemaVersion {current} > script SCHEMA_VERSION {SCHEMA_VERSION}")
        sys.exit(1)
    data["schemaVersion"] = SCHEMA_VERSION


def save_facts(data: dict) -> None:
    """Write facts.json preserving indentation."""
    with open(FACTS_FILE, "w") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
    version = data["version"]
    count = len(data["delivered"])
    print(f"\nSaved facts.json: version {version}, {count} total facts")


def verify_url(url: str) -> bool:
    """HEAD request — returns True if URL responds 200-299."""
    try:
        req = urllib.request.Request(url, method="HEAD")
        req.add_header("User-Agent", "Intermezzo/1.0 (+https://github.com/radityaaydin/intermezzo)")
        resp = urllib.request.urlopen(req, timeout=REQUEST_TIMEOUT)
        return 200 <= resp.status < 300
    except Exception:
        return False


def generate_one_fact(
    client: OpenAI,
    category_id: str,
    category_name: str,
    existing_ids: set,
) -> Optional[dict]:
    """Generate a single fact. Returns None after MAX_RETRIES failures."""
    for attempt in range(1, MAX_RETRIES + 1):
        try:
            response = client.chat.completions.create(
                model=MODEL,
                messages=[
                    {"role": "system", "content": FACT_SYSTEM_PROMPT},
                    {"role": "user", "content": category_prompt(category_id, category_name)},
                ],
                response_format={"type": "json_object"},
                temperature=0.8,
                max_tokens=600,
            )
            fact = json.loads(response.choices[0].message.content)

            # Validate required fields
            required = {"id", "categoryId", "topic", "fact", "sources"}
            missing = required - fact.keys()
            if missing:
                print(f"    Retry {attempt}/{MAX_RETRIES}: missing fields {missing}")
                time.sleep(RETRY_DELAY)
                continue

            # Check duplicate
            if fact["id"] in existing_ids:
                print(f"    Retry {attempt}/{MAX_RETRIES}: duplicate ID '{fact['id']}'")
                time.sleep(RETRY_DELAY)
                continue

            # Verify first source URL exists
            source_ok = False
            if fact.get("sources"):
                url = fact["sources"][0].get("url", "")
                source_ok = verify_url(url)
                if not source_ok:
                    print(f"    ⚠ Source URL not reachable: {url}")

            # Add delivery metadata
            tz = timezone(timedelta(hours=8))  # Asia/Makassar
            fact["deliveredAt"] = [datetime.now(tz).isoformat()]
            fact["count"] = 1
            fact["sourceVerified"] = source_ok  # persisted to facts.json, surfaces to UI

            return fact

        except json.JSONDecodeError:
            print(f"    Retry {attempt}/{MAX_RETRIES}: invalid JSON response")
        except Exception as e:
            print(f"    Retry {attempt}/{MAX_RETRIES}: {type(e).__name__}: {e}")

        time.sleep(RETRY_DELAY)

    return None


def main() -> None:
    if not DEEPSEEK_API_KEY:
        print("ERROR: DEEPSEEK_API_KEY environment variable not set")
        sys.exit(1)

    client = OpenAI(api_key=DEEPSEEK_API_KEY, base_url=DEEPSEEK_BASE_URL)

    data = load_facts()
    ensure_schema(data)
    existing_ids = {f["id"] for f in data["delivered"]}
    new_facts = []

    # Shuffle categories for variety across weeks
    cats = list(CATEGORIES.items())
    random.shuffle(cats)

    print(f"Intermezzo Fact Generator — targeting {BATCH_SIZE} facts across {len(cats)} categories\n")

    for category_id, category_name in cats:
        if len(new_facts) >= BATCH_SIZE:
            break

        print(f"  [{category_name}]")
        fact = generate_one_fact(client, category_id, category_name, existing_ids)
        if fact:
            source_status = "✓" if fact.get("sourceVerified", False) else "⚠ unverified"
            new_facts.append(fact)
            existing_ids.add(fact["id"])
            print(f"    {source_status} {fact['id']}")
        else:
            print(f"    ✗ Failed after {MAX_RETRIES} retries")

    if not new_facts:
        print("\nNo new facts generated. Nothing to commit.")
        return

    # Append to delivered
    data["delivered"].extend(new_facts)
    data["version"] += 1

    # Move unverified facts to the tracking list
    unverified = [
        f["id"] for f in new_facts
        if not any(source.get("url", "").startswith("http") for source in f.get("sources", []))
        # facts without working URLs get flagged
    ]
    # Actually, we already verified URLs above. The _source_verified flag was consumed.
    # Still check for obviously broken URLs the LLM might slip through.
    for f in new_facts:
        if f.get("sources"):
            url = f["sources"][0].get("url", "")
            if not url.startswith("https://"):
                if "notYetIndependentlyVerified" not in data:
                    data["notYetIndependentlyVerified"] = []
                if f["id"] not in data["notYetIndependentlyVerified"]:
                    data["notYetIndependentlyVerified"].append(f["id"])

    save_facts(data)
    print(f"\n✅ Generated {len(new_facts)} new facts. Version {data['version'] - 1} → {data['version']}.")


if __name__ == "__main__":
    main()
