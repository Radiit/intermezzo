#!/usr/bin/env python3
"""
Intermezzo — Weekly Fact Generator
====================================
Generates a weekly batch of facts with an OpenAI-compatible model (free tiers:
Gemini, Groq or GitHub Models), then for each candidate:

  1. Dedup     — the prompt lists existing topics for the category, and a fuzzy
                 text match rejects near-duplicates that slip through.
  2. Fact-check — downloads the cited source page and asks the model whether the
                 page supports the claim. The model must return a verbatim quote,
                 and the quote must really appear in the page text.
  3. Schedule  — "drip release": each accepted fact gets a future deliveredAt
                 date, one per day, so a weekly run gives users a new fact daily.
                 The app hides facts until their deliveredAt date.

Accepted facts are appended to facts.json and `version` is bumped. In CI the
result is opened as a pull request and merged automatically once validation
passes; there is no human review (see .github/workflows/facts.yml).

Cost: free on the providers' free tiers (rate-limited). A run makes at most
~2 requests per attempt (draft + fact-check).

Environment variables:
  FACTS_PROVIDER     — gemini (default) | groq | github | cloudflare
  FACTS_API_KEY      — API key for the provider (for github, GITHUB_TOKEN with
                       `models: read` is used when this is unset)
  FACTS_MODEL        — optional; overrides the provider's default model
  FACTS_BASE_URL     — overrides the provider's endpoint (required for cloudflare)
  FACTS_SUMMARY      — optional path; a Markdown review summary is written there
  GITHUB_OUTPUT      — set by GitHub Actions; receives new_count and version
  ALLOW_UNVERIFIED=1 — keep facts whose source could not be confirmed
                       (shipped with sourceVerified=false → ⚠ badge in the app)
"""

import argparse
import difflib
import json
import os
import random
import re
import sys
import time
import urllib.request
from datetime import datetime, timedelta, timezone
from html.parser import HTMLParser
from typing import List, Optional, Tuple

import openai
from openai import OpenAI

# ── Config ────────────────────────────────────────────────────────────────

# Any OpenAI-compatible chat endpoint works. Pick one with FACTS_PROVIDER and
# override the model with FACTS_MODEL when a default is retired.
PROVIDERS = {
    #            base URL                                                   default model
    "gemini": ("https://generativelanguage.googleapis.com/v1beta/openai/", "gemini-flash-latest"),
    "groq":   ("https://api.groq.com/openai/v1",                           "llama-3.3-70b-versatile"),
    "github": ("https://models.github.ai/inference",                       "openai/gpt-4.1-mini"),
    # Workers AI behind cloudflare/llm-worker (free allowance only). The URL is
    # your Worker's, so FACTS_BASE_URL is required: https://<worker>.workers.dev/v1
    "cloudflare": ("",                                                     "@cf/meta/llama-3.3-70b-instruct-fp8-fast"),
}
PROVIDER = os.environ.get("FACTS_PROVIDER") or "gemini"
if PROVIDER not in PROVIDERS:
    sys.exit(f"ERROR: FACTS_PROVIDER must be one of {', '.join(PROVIDERS)} (got {PROVIDER!r})")
BASE_URL = os.environ.get("FACTS_BASE_URL") or PROVIDERS[PROVIDER][0]
MODEL = os.environ.get("FACTS_MODEL") or PROVIDERS[PROVIDER][1]
if not BASE_URL:
    sys.exit(f"ERROR: provider {PROVIDER!r} needs FACTS_BASE_URL (your endpoint URL).")
# GitHub Models authenticates with the Actions token; the others need their own key.
API_KEY = os.environ.get("FACTS_API_KEY") or (os.environ.get("GITHUB_TOKEN", "") if PROVIDER == "github" else "")

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FACTS_FILE = os.path.join(REPO_ROOT, "intermezzo", "viewmodels", "facts.json")

BATCH_SIZE = 7             # facts per weekly run = one release per day
MAX_ATTEMPTS = 20          # total generation attempts per run
MAX_BUFFER_DAYS = 14       # skip the run if this many facts are already scheduled
REQUEST_TIMEOUT = 15       # seconds for source page download
MAX_PAGE_BYTES = 2_000_000
PAGE_TEXT_FOR_CHECK = 15_000   # characters of page text sent to the fact-checker
RETRY_DELAY = 2            # seconds between failed attempts
RATE_LIMIT_WAIT = 65       # seconds to wait after a per-minute rate limit
MAX_RATE_LIMIT_HITS = 3    # after this many 429s, assume the daily quota is gone
DUPLICATE_THRESHOLD = 0.75 # difflib ratio on normalized fact text
ALLOW_UNVERIFIED = os.environ.get("ALLOW_UNVERIFIED") == "1"

RELEASE_TZ = timezone(timedelta(hours=8))  # Asia/Makassar
RELEASE_HOUR = 7                           # facts unlock at 07:00 local time

USER_AGENT = "Intermezzo/1.0 (+https://github.com/Radiit/intermezzo)"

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
3. CONCISE — 1-2 sentences, at most 280 characters, the surprising part first. Zero filler.
4. SOURCED — provide at least 1 real, existing Wikipedia or reputable science publication URL.

Return ONLY valid JSON with exactly this schema:
{
  "id": "kebab-case-unique-descriptive-id",
  "categoryId": "<category_id>",
  "topic": "SpecificField/SubTopic",
  "fact": "1-2 sentences (max 280 characters), surprising part first.",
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



FACT_CHECK_PROMPT = """You are a strict fact-checker. You get a CLAIM and the TEXT of the web page cited as its source.
Decide whether the page text itself supports every factual element of the claim (numbers, names, dates, mechanisms).
Do not use outside knowledge: if the page does not state it, it is not supported.

Return ONLY JSON:
{
  "supported": true or false,
  "quote": "a verbatim sentence copied exactly from the page text that best supports the claim, or empty string",
  "reason": "one short sentence"
}"""


def dedup_prompt(existing_topics: List[str]) -> str:
    if not existing_topics:
        return ""
    listing = "\n".join(f"- {t}" for t in existing_topics[-150:])
    return f"""

These facts already exist in this category. Do NOT repeat them or write a close variant of any of them:
{listing}"""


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
        f.write("\n")
    print(f"\nSaved facts.json: version {data['version']}, {len(data['delivered'])} total facts")


# ── Dedup ──────────────────────────────────────────────────────────────────

def normalize(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"[^a-z0-9 ]+", " ", text.lower())).strip()


def find_near_duplicate(candidate: dict, existing: List[dict]) -> Optional[str]:
    """Return the id of an existing fact that is too similar, if any."""
    cand_text = normalize(candidate.get("fact", ""))
    cand_id = candidate.get("id", "")
    for other in existing:
        if other.get("id") == cand_id:
            return other["id"]
        ratio = difflib.SequenceMatcher(None, cand_text, normalize(other.get("fact", ""))).ratio()
        if ratio >= DUPLICATE_THRESHOLD:
            return other["id"]
    return None


# ── Model call ─────────────────────────────────────────────────────────────

def parse_json(text: str) -> dict:
    """Parse a model's JSON answer, tolerating code fences and surrounding prose.

    Providers without a strict JSON mode often wrap the object in ```json fences or
    add a sentence around it. Raises json.JSONDecodeError when there is no object.
    """
    text = (text or "").strip()
    fenced = re.match(r"^```(?:json)?\s*(.*?)\s*```$", text, re.DOTALL)
    if fenced:
        text = fenced.group(1)
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        start, end = text.find("{"), text.rfind("}")
        if start == -1 or end <= start:
            raise
        return json.loads(text[start:end + 1])


def chat(client: OpenAI, **kwargs):
    """chat.completions.create with a clear failure when the endpoint is wrong.

    The OpenAI client returns the raw body as a `str` when the server answers
    with a non-JSON content type (a wrong URL, a proxy, a login page). Without
    this check that surfaces as "'str' object has no attribute 'choices'".
    """
    response = client.chat.completions.create(**kwargs)
    if not hasattr(response, "choices"):
        fail(f"{BASE_URL} returned a non-chat response "
             f"({type(response).__name__}): {str(response)[:300]!r}. "
             "Check FACTS_PROVIDER, FACTS_BASE_URL, FACTS_MODEL and the API key.")
    return response


# ── Source fact-check ──────────────────────────────────────────────────────

class _TextExtractor(HTMLParser):
    """Visible text from HTML, skipping script/style/nav chrome."""
    SKIP = {"script", "style", "noscript", "svg", "nav", "footer", "header"}

    def __init__(self) -> None:
        super().__init__()
        self.parts: List[str] = []
        self.depth = 0

    def handle_starttag(self, tag, attrs):
        if tag in self.SKIP:
            self.depth += 1

    def handle_endtag(self, tag):
        if tag in self.SKIP and self.depth > 0:
            self.depth -= 1

    def handle_data(self, data):
        if self.depth == 0:
            self.parts.append(data)


def fetch_page_text(url: str) -> Optional[str]:
    """GET the page and return its visible text, or None if unreachable."""
    if not url.startswith("https://"):
        return None
    try:
        req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        with urllib.request.urlopen(req, timeout=REQUEST_TIMEOUT) as resp:
            if not (200 <= resp.status < 300):
                return None
            raw = resp.read(MAX_PAGE_BYTES)
            charset = resp.headers.get_content_charset() or "utf-8"
        html = raw.decode(charset, errors="ignore")
    except Exception as e:
        print(f"    ⚠ Could not fetch source: {type(e).__name__}: {e}")
        return None
    parser = _TextExtractor()
    parser.feed(html)
    text = re.sub(r"\s+", " ", " ".join(parser.parts)).strip()
    return text or None


MAX_QUOTE_CHARS = 300


def trim_quote(quote: str) -> str:
    """Keep a source quote short: at most MAX_QUOTE_CHARS, cut at a word boundary."""
    quote = re.sub(r"\s+", " ", quote).strip().strip('"“”')
    if len(quote) <= MAX_QUOTE_CHARS:
        return quote
    cut = quote[: MAX_QUOTE_CHARS - 3].rsplit(" ", 1)[0]
    return cut + "…"


def today_utc() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%d")


def quote_in_page(quote: str, page_text: str) -> bool:
    """Guard against the checker inventing a quote: it must appear in the page."""
    q = normalize(quote)
    return len(q) >= 20 and q in normalize(page_text)


def fact_check(client: OpenAI, fact: dict) -> Tuple[bool, str]:
    """Returns (verified, note). verified=True only if the source page supports the claim."""
    sources = fact.get("sources") or []
    if not sources:
        return False, "no source"
    url = sources[0].get("url", "")
    page_text = fetch_page_text(url)
    if not page_text:
        return False, f"source unreachable: {url}"

    response = chat(
        client,
        model=MODEL,
        messages=[
            {"role": "system", "content": FACT_CHECK_PROMPT},
            {"role": "user", "content": f"CLAIM:\n{fact['fact']}\n\nPAGE TEXT ({url}):\n{page_text[:PAGE_TEXT_FOR_CHECK]}"},
        ],
        response_format={"type": "json_object"},
        temperature=0,
        max_tokens=400,
    )
    verdict = parse_json(response.choices[0].message.content)
    quote = verdict.get("quote", "") or ""
    if not verdict.get("supported"):
        return False, f"not supported: {verdict.get('reason', '')}"
    if not quote_in_page(quote, page_text):
        return False, "checker quote not found in page"
    return True, quote


# ── Quiz ("guess first") ───────────────────────────────────────────────────
#
# Each fact gets one 3-option question, written from the fact and its verified
# source quote. It is checked twice before it can be shown:
#   1. code: the correct option's words and numbers must appear in the fact or quote;
#   2. model, blind: it answers the question from the fact + quote without seeing
#      which option was marked, and must pick the same one.
# A failed quiz never rejects the fact; the fact just stays in statement mode.

from validate_facts import quiz_errors  # noqa: E402  (same rules as the validator)
import images  # noqa: E402  (photo of the day)

MAX_FACT_CHARS = 280

QUIZ_PROMPT = """You write ONE multiple-choice question for a daily trivia app, from a FACT and a QUOTE from its source.
The question appears alone on a phone's Home Screen, so a person who has NOT read the fact must understand exactly what is asked.

Rules:
- Name the subject in the question. 6 to 16 words, at most 110 characters, ends with "?".
- Ask about the most surprising part of the fact.
- The correct answer must be stated in the QUOTE or the FACT, using the same words or number.
- Exactly 3 choices, each 1-24 characters: short answers (a number with its unit, a name, a word or a short phrase). Never a sentence. No periods.
- All three choices use the same format and unit, and the two wrong ones are clearly wrong according to the fact.
- No trick wording, no "all of the above". Put the correct choice at a random position.

Good: "How many hearts does an octopus have?" -> ["One", "Two", "Three"]
Good: "Roughly how much would a teaspoon of neutron star weigh on Earth?" -> ["1 ton", "1 million tons", "1 billion tons"]
Bad: "How many hearts?" (no subject)   Bad: "Who described?" (no subject or object)
Bad: ["1m", "600 million", "300m"] (mixed units)

Return ONLY JSON: {"question": "...", "choices": ["...", "...", "..."], "answer": <0, 1 or 2>}"""

QUIZ_VERIFY_PROMPT = """You check a trivia question against a FACT and a QUOTE from its source.
1. Using ONLY the fact and the quote, which choice answers the question? If none of them, or more than one of them, is supported, say so.
2. Standalone: shown alone without the fact, does the question name its subject and say what is asked?
   Answer true when it names the thing it is about (a person, animal, object, place or idea) and asks one clear thing about it.
   Answer false ONLY when the subject is missing or unclear, as in "How many hearts?" or "Who described it?".
   It is fine, and expected, that the answer needs knowledge: do NOT answer false because the question leaves out a date, a unit,
   a condition or a detail that is in the fact or quote, or because a reader would need the fact to answer it.

Return ONLY JSON: {"answer": <0, 1, 2 or null>, "ambiguous": <true or false>, "standalone": <true or false>, "reason": "<short>"}"""

_STOP = {"the", "a", "an", "of", "and", "or", "in", "on", "to", "for", "by", "with", "at", "its", "it"}


def _numbers(text: str) -> List[str]:
    return [n.replace(",", "") for n in re.findall(r"\d[\d,]*(?:\.\d+)?", text)]


def quiz_code_check(quiz: dict, fact_text: str, quote: str) -> Tuple[bool, str]:
    """Deterministic part of the quiz check."""
    errors = quiz_errors(quiz)
    if errors:
        return False, "; ".join(errors)
    support = f"{fact_text} {quote}"
    correct = quiz["choices"][quiz["answer"]]
    support_numbers = set(_numbers(support))
    if any(n not in support_numbers for n in _numbers(correct)):
        return False, f"number in the answer '{correct}' is not in the fact or quote"
    support_words = set(normalize(support).split())
    words = [w for w in normalize(correct).split() if w not in _STOP and len(w) > 2 and not w.isdigit()]
    missing = [w for w in words if w not in support_words]
    if missing:
        return False, f"answer '{correct}' not found in the fact or quote ({', '.join(missing)})"
    return True, "ok"


QUIZ_TRIES_PER_RUN = 2    # a rejected quiz gets one more try, told why it was rejected
MAX_QUIZ_ATTEMPTS = 3     # runs (days) a fact is tried before it stays in statement mode


def make_quiz(client: OpenAI, fact_text: str, quote: str) -> Tuple[Optional[dict], str]:
    """Write and check a quiz, retrying once with the rejection reason.
    Returns (quiz or None, note). API errors propagate."""
    feedback = ""
    note = "quiz rejected"
    for _ in range(QUIZ_TRIES_PER_RUN):
        quiz, note = _make_quiz_once(client, fact_text, quote, feedback)
        if quiz:
            return quiz, note
        feedback = note
    return None, note


def _make_quiz_once(client: OpenAI, fact_text: str, quote: str, feedback: str) -> Tuple[Optional[dict], str]:
    retry = (f"\n\nYOUR PREVIOUS QUESTION WAS REJECTED: {feedback}\nWrite a different, better one."
             if feedback else "")
    response = chat(
        client,
        model=MODEL,
        messages=[
            {"role": "system", "content": QUIZ_PROMPT},
            {"role": "user", "content": f"FACT:\n{fact_text}\n\nQUOTE:\n{quote or '(none)'}{retry}"},
        ],
        response_format={"type": "json_object"},
        temperature=0.4,
        max_tokens=250,
    )
    raw = parse_json(response.choices[0].message.content)
    quiz = {"question": str(raw.get("question", "")).strip(),
            "choices": [str(c).strip() for c in (raw.get("choices") or [])],
            "answer": raw.get("answer")}
    ok, note = quiz_code_check(quiz, fact_text, quote)
    if not ok:
        return None, f"quiz rejected: {note}"

    response = chat(
        client,
        model=MODEL,
        messages=[
            {"role": "system", "content": QUIZ_VERIFY_PROMPT},
            {"role": "user", "content": f"FACT:\n{fact_text}\n\nQUOTE:\n{quote or '(none)'}\n\n"
                                        f"QUESTION: {quiz['question']}\nCHOICES: {json.dumps(quiz['choices'])}"},
        ],
        response_format={"type": "json_object"},
        temperature=0,
        max_tokens=150,
    )
    verdict = parse_json(response.choices[0].message.content)
    if verdict.get("ambiguous") or verdict.get("answer") != quiz["answer"]:
        return None, f"quiz rejected by blind check: {verdict.get('reason', '')}"
    if verdict.get("standalone") is not True:
        return None, f"quiz rejected: question is not clear on its own ({verdict.get('reason', '')})"
    return quiz, "ok"


def attach_quiz(client: OpenAI, fact: dict) -> str:
    """Add a checked quiz to `fact` when possible; always records the attempt."""
    try:
        quiz, note = make_quiz(client, fact["fact"], fact.get("sourceQuote", ""))
    except (json.JSONDecodeError, ValueError, TypeError) as e:
        quiz, note = None, f"quiz failed: {type(e).__name__}"
    if quiz:
        fact["quiz"] = quiz
    else:
        fact.pop("quiz", None)
    fact["quizChecked"] = today_utc()
    fact["quizAttempts"] = int(fact.get("quizAttempts", 0)) + 1
    return note


# ── Generation ─────────────────────────────────────────────────────────────

REQUIRED_FIELDS = {"id", "categoryId", "topic", "fact", "sources"}


def generate_candidate(client: OpenAI, category_id: str, category_name: str,
                       existing_topics: List[str]) -> Optional[dict]:
    response = chat(
        client,
        model=MODEL,
        messages=[
            {"role": "system", "content": FACT_SYSTEM_PROMPT},
            {"role": "user", "content": category_prompt(category_id, category_name) + dedup_prompt(existing_topics)},
        ],
        response_format={"type": "json_object"},
        temperature=0.8,
        max_tokens=600,
    )
    fact = parse_json(response.choices[0].message.content)
    missing = REQUIRED_FIELDS - fact.keys()
    if missing:
        print(f"    ✗ missing fields {missing}")
        return None
    fact["categoryId"] = category_id  # never trust the model to echo it correctly
    fact.pop("quiz", None)  # quizzes are written later, from the verified quote
    if len(fact["fact"]) > MAX_FACT_CHARS:
        print(f"    ✗ too long ({len(fact['fact'])} > {MAX_FACT_CHARS} chars)")
        return None
    return fact


# ── Drip schedule ──────────────────────────────────────────────────────────

def parse_date(value: str) -> Optional[datetime]:
    try:
        dt = datetime.fromisoformat(value)
    except ValueError:
        return None
    return dt if dt.tzinfo else dt.replace(tzinfo=RELEASE_TZ)


def release_date(fact: dict) -> Optional[datetime]:
    dates = [d for d in (parse_date(v) for v in fact.get("deliveredAt", [])) if d]
    return min(dates) if dates else None


def release_slots(existing: List[dict], count: int, now: datetime) -> List[datetime]:
    """One slot per day at RELEASE_HOUR, starting after the last scheduled fact
    (or tomorrow, whichever is later)."""
    tomorrow = (now.astimezone(RELEASE_TZ) + timedelta(days=1)).replace(
        hour=RELEASE_HOUR, minute=0, second=0, microsecond=0)
    last = max((d for d in (release_date(f) for f in existing) if d), default=None)
    start = tomorrow
    if last is not None:
        after_last = (last.astimezone(RELEASE_TZ) + timedelta(days=1)).replace(
            hour=RELEASE_HOUR, minute=0, second=0, microsecond=0)
        start = max(start, after_last)
    return [start + timedelta(days=i) for i in range(count)]


def scheduled_ahead(existing: List[dict], now: datetime) -> int:
    return sum(1 for f in existing if (release_date(f) or now) > now)


# ── Reporting ──────────────────────────────────────────────────────────────

def write_summary(path: str, data: dict, accepted: List[dict], rejected: List[Tuple[str, str]]) -> None:
    lines = [
        f"## Weekly facts — version {data['version']}",
        "",
        f"{len(accepted)} new facts, released one per day. This PR is merged automatically once validation passes; each claim is listed with the source quote the checker used.",
        "",
        "| Release | Category | Fact | Source check |",
        "|---|---|---|---|",
    ]
    for f in accepted:
        rel = f["deliveredAt"][0][:10] if f.get("deliveredAt") else "undated"
        url = f["sources"][0]["url"] if f.get("sources") else ""
        check = "✅" if f.get("sourceVerified") else "⚠️ unverified"
        note = f.pop("_check_note", "").replace("|", "\\|")
        text = f["fact"].replace("|", "\\|")
        q = f.get("quiz")
        quiz_line = (f"<br>❓ {q['question']} → **{q['choices'][q['answer']]}**".replace("|", "\\|") if q else "<br>· no quiz")
        lines.append(f"| {rel} | {f['categoryId']} | **{f['id']}**<br>{text}{quiz_line} | {check} [source]({url})<br><sub>{note}</sub> |")
    if rejected:
        lines += ["", "<details><summary>Rejected candidates</summary>", ""]
        lines += [f"- `{cid}` — {why}" for cid, why in rejected]
        lines += ["", "</details>"]
    with open(path, "w") as fh:
        fh.write("\n".join(lines) + "\n")


def set_output(**values) -> None:
    path = os.environ.get("GITHUB_OUTPUT")
    if not path:
        return
    with open(path, "a") as fh:
        for k, v in values.items():
            fh.write(f"{k}={v}\n")


# ── Main ───────────────────────────────────────────────────────────────────

def fail(message: str) -> None:
    """Exit non-zero so the Actions run goes red and GitHub notifies the owner."""
    print(f"\n::error::{message}")
    sys.exit(1)


# Errors that will not fix themselves on retry: bad or missing token (401),
# token without `models: read` (403), unknown model (404), billing (402).
FATAL_STATUS = {401, 402, 403, 404}


def parse_args(argv: Optional[List[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Generate new Intermezzo facts.")
    parser.add_argument(
        "--backfill", type=int, metavar="N",
        help="Add up to N facts that are visible immediately (no release date). "
             "Used to fill the pool; ignores the scheduled-ahead buffer.")
    parser.add_argument(
        "--until-total", type=int, metavar="N",
        help="With --backfill: stop once the pool has N facts, and never add more than the gap. "
             "Lets a scheduled backfill switch itself off.")
    args = parser.parse_args(argv)
    if args.backfill is not None and not 1 <= args.backfill <= 50:
        parser.error("--backfill must be between 1 and 50")
    if args.until_total is not None and args.backfill is None:
        parser.error("--until-total needs --backfill")
    return args


def main(argv: Optional[List[str]] = None) -> None:
    args = parse_args(argv)
    backfill = args.backfill is not None
    target = args.backfill if backfill else BATCH_SIZE
    max_attempts = target * 3 if backfill else MAX_ATTEMPTS
    # Weekly runs take at most 2 per category; a backfill spreads wider.
    per_category_cap = max(2, -(-target // 10) + 1) if backfill else 2

    if not API_KEY:
        fail(f"No API key for provider {PROVIDER!r}. Set FACTS_API_KEY"
             + (" (or GITHUB_TOKEN with `models: read`)." if PROVIDER == "github" else "."))

    client = OpenAI(api_key=API_KEY, base_url=BASE_URL)
    data = load_facts()
    ensure_schema(data)
    existing: List[dict] = data["delivered"]
    now = datetime.now(RELEASE_TZ)

    if backfill and args.until_total is not None:
        remaining = args.until_total - len(existing)
        if remaining <= 0:
            print(f"The pool already has {len(existing)} facts (goal {args.until_total}). Nothing to do.")
            set_output(new_count=0, version=data["version"])
            return
        if remaining < target:
            target = remaining
            max_attempts = target * 3
            per_category_cap = max(2, -(-target // 10) + 1)

    ahead = scheduled_ahead(existing, now)
    if not backfill and ahead >= MAX_BUFFER_DAYS:
        print(f"{ahead} facts already scheduled (limit {MAX_BUFFER_DAYS}). Nothing to do.")
        set_output(new_count=0, version=data["version"])
        return

    print(f"Intermezzo Fact Generator — model {MODEL}, target {target} facts{' (backfill, undated)' if backfill else ''}, {ahead} already scheduled\n")

    accepted: List[dict] = []
    rejected: List[Tuple[str, str]] = []
    # Favor categories with the fewest facts, with some randomness for variety.
    counts = {cid: sum(1 for f in existing if f["categoryId"] == cid) for cid in CATEGORIES}
    order = sorted(CATEGORIES, key=lambda c: (counts[c], random.random()))

    # Topics the checker already rejected in this run: told to the model so it
    # does not spend more calls re-proposing them.
    tried: List[Tuple[str, str]] = []

    attempts = 0
    rate_limit_hits = 0
    while len(accepted) < target and attempts < max_attempts:
        category_id = order[attempts % len(order)]
        attempts += 1
        if sum(1 for f in accepted if f["categoryId"] == category_id) >= per_category_cap:
            continue
        name = CATEGORIES[category_id]
        topics = [f"{f['id']} ({f['topic']})" for f in existing + accepted if f["categoryId"] == category_id]
        topics += [label for cid, label in tried if cid == category_id]
        print(f"  [{name}] attempt {attempts}/{max_attempts}")
        try:
            fact = generate_candidate(client, category_id, name, topics)
            if fact is None:
                time.sleep(RETRY_DELAY)
                continue
            dup = find_near_duplicate(fact, existing + accepted)
            if dup:
                print(f"    ✗ duplicate of '{dup}'")
                rejected.append((fact["id"], f"near-duplicate of `{dup}`"))
                tried.append((category_id, f"{fact['id']} ({fact.get('topic', '')})"))
                continue
            verified, note = fact_check(client, fact)
            if not verified and not ALLOW_UNVERIFIED:
                print(f"    ✗ {note}")
                rejected.append((fact["id"], note))
                tried.append((category_id, f"{fact['id']} ({fact.get('topic', '')})"))
                continue
            fact["sourceVerified"] = verified
            fact["checkedAt"] = today_utc()
            if verified:
                fact["sourceQuote"] = trim_quote(note)
                try:
                    quiz_note = attach_quiz(client, fact)
                except openai.RateLimitError:
                    quiz_note = "quiz skipped: rate limited (the quiz mode will retry)"
                print(f"    {'?' if fact.get('quiz') else '·'} {quiz_note}")
            try:
                image, _ = images.find_image(fact)
                if image:
                    fact["image"] = image
                fact["imageChecked"] = today_utc()
            except Exception as e:  # a photo is a bonus; never lose the fact over it
                print(f"    · photo lookup failed: {type(e).__name__}")
            fact["_check_note"] = note
            accepted.append(fact)
            print(f"    {'✓' if verified else '⚠'} {fact['id']}")
        except json.JSONDecodeError:
            print("    ✗ invalid JSON response")
            time.sleep(RETRY_DELAY)
        except openai.RateLimitError as e:
            rate_limit_hits += 1
            print(f"    ✗ rate limited ({rate_limit_hits}/{MAX_RATE_LIMIT_HITS}): {e}")
            if rate_limit_hits >= MAX_RATE_LIMIT_HITS:
                break  # likely the daily quota; keep whatever was accepted
            time.sleep(RATE_LIMIT_WAIT)
        except openai.APIStatusError as e:
            if e.status_code in FATAL_STATUS:
                set_output(new_count=0, version=data["version"])
                fail(f"Model API returned {e.status_code} for {MODEL}, stopping: {e}")
            print(f"    ✗ APIStatusError {e.status_code}: {e}")
            time.sleep(RETRY_DELAY)
        except Exception as e:
            print(f"    ✗ {type(e).__name__}: {e}")
            time.sleep(RETRY_DELAY)

    if not accepted:
        set_output(new_count=0, version=data["version"])
        fail(f"No new facts accepted after {attempts} attempts "
             f"({len(rejected)} rejected, {rate_limit_hits} rate limits). Check the log above.")

    if backfill:
        # Undated: visible at once, never shown as a past "fact of the day".
        for fact in accepted:
            fact["deliveredAt"] = []
            fact["count"] = 1
    else:
        for fact, slot in zip(accepted, release_slots(existing, len(accepted), now)):
            fact["deliveredAt"] = [slot.isoformat(timespec="seconds")]
            fact["count"] = 1

    data["version"] += 1
    summary_path = os.environ.get("FACTS_SUMMARY")
    if summary_path:
        write_summary(summary_path, data, accepted, rejected)
    for fact in accepted:
        fact.pop("_check_note", None)

    existing.extend(accepted)
    save_facts(data)
    set_output(new_count=len(accepted), version=data["version"])
    if backfill:
        print(f"\n✅ {len(accepted)} facts added (undated). Version {data['version']}.")
    else:
        first, last = accepted[0]["deliveredAt"][0][:10], accepted[-1]["deliveredAt"][0][:10]
        print(f"\n✅ {len(accepted)} new facts scheduled {first} → {last}. Version {data['version']}.")


if __name__ == "__main__":
    main()
