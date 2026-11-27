"""Shared fixtures for the pipeline tests."""
import json
import os
import tempfile
from datetime import datetime, timedelta, timezone

import httpx
import openai

TZ = timezone(timedelta(hours=8))


def make_fact(fact_id, category="space-physics", delivered=None, **extra):
    fact = {
        "id": fact_id,
        "categoryId": category,
        "topic": "Topic " + fact_id,
        "fact": f"Unique statement number {fact_id} about the world and its curious details.",
        "deliveredAt": delivered if delivered is not None else [],
        "count": 1,
        "sources": [{"url": "https://example.com/a", "domain": "example.com"}],
    }
    fact.update(extra)
    return fact


def make_data(facts, version=1):
    categories = [
        {"id": c, "name": c, "color": "#112233", "description": "d"}
        for c in ("space-physics", "life-sciences")
    ]
    return {"schemaVersion": 1, "version": version, "categories": categories, "delivered": facts}


def write_facts_file(data):
    handle = tempfile.NamedTemporaryFile("w", suffix=".json", delete=False)
    json.dump(data, handle)
    handle.close()
    return handle.name


def status_error(code, message="boom"):
    request = httpx.Request("POST", "https://models.github.ai/inference/chat/completions")
    return openai.APIStatusError(message, response=httpx.Response(code, request=request), body=None)


def iso(days_from_now, hour=7):
    day = (datetime.now(TZ) + timedelta(days=days_from_now)).replace(
        hour=hour, minute=0, second=0, microsecond=0)
    return day.isoformat(timespec="seconds")
