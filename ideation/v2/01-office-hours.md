# Intermezzo v2: Office Hours (retention re-run)

Stage 1, re-run on 2026-12-01 because of new first-hand evidence. Mode: startup. Autonomous; every invented answer is in [ASSUMPTIONS.md](ASSUMPTIONS.md).
v1 docs (`ideation/01-03`) stay as they were; this cycle builds on them.

## The new evidence (the only real user observation we have)

The builder, who is also the target user, said on 2026-12-01:
- "I just don't use it. I got the push notification, but I ignore it."
- "I use the widget but I don't read it." The widget is installed and ignored.
- What would bring him back daily: **guess first** (a quick guess before the fact is revealed).

Code facts that explain it:
- The widget offers two actions: turn the page of a long fact, and save it (`intermezzoWidget/WidgetIntents.swift`). Neither asks the user anything.
- The notification body is a statement: the fact's first sentence (`DailyNotifications.swift`, `NotificationPlan.preview`).
- Facts are long. The generator asks for 2-4 sentences (`FACT_SYSTEM_PROMPT` in `scripts/generate_facts.py`); typical facts run 400-550 characters. On a widget that is a wall of text.
- Content is no longer the problem: 108 facts on `main` (version 12), 62 with a verified source quote, and the daily/weekly pipeline runs on its own.

## The six forcing questions, re-answered

### 1. Demand reality
Still nobody is desperate, and now we know more: the one committed user does not engage. A passive fact is **wallpaper**: pleasant, ignorable, and ignored. The v1 premise "one trusted fact a day" is necessary but not sufficient.

### 2. Status quo
People who do play a daily thing play an *active* one: Wordle, NYT Connections, a daily crossword. Their loop is: one small challenge, commit an answer, see the reveal, come back tomorrow. Practitioner write-ups credit "commit before reveal" and "one a day" for that habit ([UX Mag](https://uxmag.com/articles/the-fascinating-psychology-tricks-that-make-wordle-so-addictive), [HackerNoon](https://hackernoon.com/i-built-wordle-for-opinions-heres-how-17-psychology-tricks-keep-users-coming-back)). The strongest numbers are commercial, not studies: NYT reports 9M+ Games subscribers ([Ivey](https://ivey.uwo.ca/hba/blog/2025/03/the-daily-puzzle-phenomenon-how-nyt-turned-games-into-a-subscription-goldmine)).

### 3. Desperate specificity
Same person as v1 (widget user who likes trivia and distrusts wrong facts), plus one behavioral detail we have now observed: **they glance, they don't read**. Anything that needs reading before it pays off loses.

### 4. Narrowest wedge
**"A two-second question on your Home Screen, answered with a sourced fact."**
- The widget asks one multiple-choice question. You tap an answer right on the widget.
- The widget flips to the result: right or wrong, the one-line answer, and "see the source".
- The app is where you go *after* you're curious: the full fact, the exact source quote, the sources.

Trust stays the differentiator, and gets stronger: every answer is backed by a quote from a real page.

### 5. Observation
One user, one week of non-use. That is thin but decisive, because it is the user we designed for. The next observation must be cheap and fast: the builder plus 3 friends use the question version for 7 days.

### 6. Future fit
AI makes facts free; a *ritual* is not. A daily question with honest, checkable answers is harder to copy than a content pile, and it fits the widget surface Apple keeps investing in (interactive widgets, notification actions).

## Problem statement (v2)

Intermezzo delivers a trustworthy fact a day, but it asks nothing of the user, so even its builder ignores the widget and the notification. The product must turn each fact into a **two-second question** that can be answered where the user already looks (widget, notification), and reward the answer with the sourced fact.

## The one risk we must design around

A quiz built from AI content can **plant wrong ideas**: a distractor shown on a Home Screen can be remembered as true. The v2 design must never show a false *statement*. Questions, not claims; short options, not sentences; the correct answer must be supported by the source quote.

## Open questions (answered autonomously, see ledger)
1. Multiple choice (3 options) or true/false? (A1: 3 options, because true/false shows a false claim half the time.)
2. Answer on the widget itself, or tap through to the app? (A2: on the widget, since that is where the glance happens.)
3. Streaks? (A6: not in v2. The user picked "guess first", not streaks. Show a quiet "answered N days" count only.)
