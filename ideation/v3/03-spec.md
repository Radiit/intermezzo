# Intermezzo v3: Spec (collections)

Built from [02-ceo-review.md](02-ceo-review.md). Branch: `feat/collected-facts`.

## Problem
Every released fact is open on day one, so the app's surprise runs out in a sitting.

## Goal
Each person owns only the facts they collected. Collecting happens one day at a time.

## Collect rule
A fact becomes collected when any of these happens on device:
1. Today shows it (app foreground, TodayView appears with that fact).
2. The person opens the app from the widget (deep link carries the fact ID).
3. The person answers its question, or bookmarks it.
4. Catch-up: answering a locked past day's question in Past facts (max one per calendar day).

## Data
- `CollectionStore` in the App Group defaults: `collectedIds: Set<String>`, `firstDay: Day`, `lastCatchUp: Day?`.
- Migration, run once on first launch of v3: if the app has any prior state (FactStore cache, bookmarks or quiz log), add every fact released up to today, plus bookmarks and answered facts. Fresh installs start empty.
- iCloud KVS mirror of `collectedIds` (union-merge on change). Optional for the first PR.

## UI
- **Today:** count "N collected" next to the played/right count.
- **Explore:** category rows show "collected of total"; locked categories greyed, not hidden. Fact lists only show collected facts.
- **Search:** results from collected facts only. If locked facts match, one quiet row: "N more in facts you haven't collected".
- **Past facts:** from `firstDay` (or launchDay for grandfathered users). Missed days are locked rows with a "Catch up" action when today's catch-up is unused.
- **Empty state (new users):** one line, "Every day adds a fact to your collection."

## Out of scope
Badges, sharing a count, leaderboards, points, analytics.

## Tests (Swift Testing)
- Collect rule: Today, answer, bookmark, widget deep link each add the ID once.
- Catch-up limited to one per day.
- Migration: existing state yields every released fact; fresh install yields empty.
- Explore/Search filters return only collected facts; locked counts are right.
- Past facts start at `firstDay` and mark missed days.

## Acceptance
- A fresh install shows exactly one collected fact on day one.
- An existing user sees no lost facts after updating.
- Screenshots of Today, Explore, Search and Past facts in both states.

## Open questions for Gustavo
1. Should widget-only days count (tap to collect), or must people open the app?
2. Should missed days be catchable, or locked forever?
3. Grandfather existing users, or flush them too?
4. Add iCloud sync now, or later?
