# Intermezzo: Engineering Plan Review

Stage 2b (gstack `plan-eng-review`, condensed). Reviews the scope locked in [02-ceo-review.md](02-ceo-review.md): approach B + share card + past-facts archive.
Every autonomous call is in [ASSUMPTIONS.md](ASSUMPTIONS.md).

## 1. Architecture

### Current data flow

```
 GitHub Actions (Mon 00:00 UTC)                         iPhone
 ┌──────────────────────────────┐        ┌──────────────────────────────────────┐
 │ generate_facts.py            │        │ FactStore (nonisolated)              │
 │  GitHub Models (free)        │        │  loadBestLocal(): max version of     │
 │  draft → dedup → fact-check  │        │   AppGroup | Documents | bundles     │
 │  (quote must be in page)     │        │  fetchRemote(): ETag GET, persist    │
 │  drip: 1 fact/day, 07:00 WITA│        │        │                             │
 │ validate_facts.py            │        │        ▼                             │
 │ PR bot/weekly-facts → main   │──raw──▶│ FactLoader.shared (@MainActor)       │
 └──────────────────────────────┘ GitHub │  facts = released(allFacts)          │
                                         │        │                 │           │
                                         │        ▼                 ▼           │
                                         │  TodayView/Explore   Widget timeline │
                                         │  WidgetState.dailyIndex (shared)     │
                                         └──────────────────────────────────────┘
```

The split is sound: `FactStore` is pure I/O and runs in both targets; `FactLoader` is UI state. The `ETag`, schema-version and max-version logic in `FactStore` is careful work. Keep it.

### Problem: the daily pick is wrong in three ways

`WidgetState.dailyIndex(count:on:)` returns `(dayOfYear - 1) % count`, where `count` is the number of *released* facts.

1. **Repeats.** With 46 facts, day 47 repeats day 1.
2. **Jumps.** The drip releases one fact per day, so `count` grows by one each day. `(d-1) % n` and `d % (n+1)` are unrelated indexes: the "fact of the day" is effectively random, can repeat on consecutive days, and can skip the new fact entirely.
3. **Year wrap.** On January 1 the index resets to 0.

It also ignores the design intent: the pipeline releases exactly one *new* fact per day, but today's pick may not be that fact.

### Fix: release by calendar day, pick the fact labelled with today

Treat each fact's release as a **calendar day label**, not an instant:

- `releaseDay` = the date part of `deliveredAt[0]` in its own offset. `"2026-12-01T07:00:00+08:00"` → `2026-12-01`. No schema change needed.
- A fact is visible when the user's **local** date ≥ `releaseDay`. Everyone gets the 1 December fact at their own local midnight on 1 December, in every time zone. (The facts are already public in `facts.json`, so gating by local date leaks nothing.)
- **Today's fact** = the fact whose `releaseDay` equals the local date.
- **Fallback** when no fact has today's label (pipeline gap, backfilled facts): a stable cycle over the released pool, sorted by `(releaseDay, id)`, indexed by days since a fixed anchor date. It never resets on January 1 and only changes when the pool changes.

```
DailyPick.fact(on localDate, in facts) ─┐
                                        ├─ any fact with releaseDay == localDate?  ── yes ─▶ that fact
                                        │                                          (first by id if several)
                                        └─ no ─▶ pool = released facts, sorted (releaseDay, id)
                                                 index = daysSince(anchor 2026-01-01, localDate) % pool.count
                                                 pool empty ─▶ nil (empty state)
```

One pure function, `DailyPick`, in `intermezzoWidget/` (shared by both targets). It replaces `WidgetState.dailyIndex`, and `FactStore.released` changes to local-date gating. It is the first thing to unit-test.

Widget timeline: the next reload is local midnight (already the case). The "next release inside today" branch in `makeTimeline` becomes unnecessary, because releases now happen at midnight.

### Schema change (additive, `schemaVersion` stays 1)

| Field | Type | Written by | Meaning |
|---|---|---|---|
| `sourceQuote` | `String?` | generator `fact_check()` | Verbatim sentence from `sources[0]` that supports the claim. Already computed today, then discarded. |
| `checkedAt` | `String?` (ISO date) | generator | When the source was last checked. |

Rules from CLAUDE.md that apply:
- Add both to `Fact.CodingKeys`.
- Update `generate_facts.py` and `validate_facts.py` (quote ≤ 300 chars, `checkedAt` parses).
- Check every `Fact(...)` init site: `Fact.mock` (`FactModel.swift:425`), `fallbackFact` (`intermezzoWidget.swift:24`), the empty-data fallback (`:78`), and the preview fallback (`:495`).

Older app builds ignore unknown keys, so this ships safely before the app update.

### Backfill of the 46 existing facts

A new `scripts/recheck_facts.py` runs `fact_check()` on existing facts without generating new ones. It writes `sourceVerified`, `sourceQuote`, and `checkedAt`. Facts that fail are not deleted automatically: they get `sourceVerified: false` (the app already shows a ⚠ badge) and are listed in the PR for a decision. It can run monthly later, so dead links are caught.

### New content for launch (150-fact floor)

- Facts generated for the backfill must **not** be scheduled into the future (that would take 100 days). They get `deliveredAt: []`, so `releaseDate` is nil and they are visible immediately, in Explore, Search and the fallback pool, but never labelled as a past "fact of the day". The archive stays honest.
- Add a `--backfill N` flag to the generator, with `MAX_ATTEMPTS` scaled to `N`.
- Free-tier limits mean the backfill likely needs several runs over 2–4 days (A6). The 14-day buffer check does not apply to backfill.

### Pipeline merge policy

No human review (user decision), so an unmerged PR means no facts ever ship. The workflow should merge its own PR after `validate_facts.py` passes, with `gh pr merge --squash` in the same job. The PR still exists, so every batch has a reviewable record and is easy to revert.

### Notifications

Local only, no push server, no data leaves the device.
- Opt-in toggle plus a time picker (default 08:00) in a small Settings section of the About sheet.
- Schedule the next 7 days with `UNCalendarNotificationTrigger`, using `DailyPick` over *all* facts in the file, including future ones (they are already on device). Identifier `daily-YYYY-MM-DD`, so rescheduling replaces rather than duplicates.
- Reschedule on: toggle on, time change, app becoming active, and every `facts.json` update (so a removed fact never appears in a notification).
- Content: category name as title, the hook sentence (`hookAndBody.hook`, or the first 120 characters) as body. Tap → `intermezzo://fact/<id>` (deep link already exists).

### Lock Screen widget

Add `.accessoryRectangular` (category + hook, 3 lines) and `.accessoryInline` (hook, truncated) to `supportedFamilies`. Same `DailyPick`. No paging and no buttons: Lock Screen widgets cannot use the interactive page/bookmark intents in a useful way.

### Review prompt

`@Environment(\.requestReview)` (SwiftUI). Fire once per app version, after the 3rd save, never during a save animation. Store the last-prompted version with `@AppStorage`.

### Share card

- `ShareCardView`: 1080×1350 portrait, category tint, fact text, "Source: <domain>", app name.
- Render with `ImageRenderer` and share through `ShareLink` with a `Transferable` image plus the existing `shareText`.
- **Risk:** the dither look comes from a Metal shader (`Dither.metal`). Whether `ImageRenderer` renders shader effects must be tested on device. If not, use a flat category tint on the card.

### Past-facts archive

A "Past facts" section at the bottom of Today, linking to a list of dated released facts, newest first, grouped by month. It reuses `FactRow` in a `List`. Backfilled undated facts do not appear there (they are in Explore).

### "Report a mistake"

The support page already routes wrong facts to GitHub Issues. That needs a GitHub account, which most users don't have. The plan is a prefilled `mailto:` with the fact id and text. It needs a contact address that the repo does not contain (blocking unknown, A12).

## 2. Error and rescue map

| Codepath | Failure | Detected by | Handled as | User sees |
|---|---|---|---|---|
| `FactStore.fetchRemote` | offline / timeout | `URLError` | logged, keep local data | nothing; current facts |
| `FactStore.fetchRemote` | non-200 | `FetchError.badStatus` | logged | nothing |
| `FactStore.decodeSupported` | newer schema | header check | `.unsupportedSchema`, ETag not stored | nothing; old data |
| `FactStore.loadBestLocal` | all copies missing or corrupt | `best == nil` | `FactLoader.facts = []` | "No Facts Yet" empty state; widget fallback fact |
| `DailyPick` | empty pool | returns nil | empty state | "No Facts Yet" |
| Notifications | permission denied | `requestAuthorization` result | toggle turns back off, show a "Turn on in Settings" link | explanation, no crash |
| Share card | `ImageRenderer` returns nil | nil image | share text only | normal share sheet |
| Generator | 401/402/403/404 | `APIStatusError` | exit 1 (done this session) | red run, GitHub email |
| Generator | rate limit | `RateLimitError` | wait 65s, stop after 3 | partial batch or red run |
| Generator | 0 accepted | count | exit 1 (done) | red run |
| Validator | bad batch | non-zero exit | no merge | red run |

**Silent failure still present:** all app-side `print(...)` logs vanish in release builds. That is acceptable without analytics, but switch them to `Logger` (`os`) so they show in Console during TestFlight.

## 3. Test plan

There are no tests today. Add a Swift Testing target `intermezzoTests` plus Python `unittest` (stdlib only).

```
Swift (intermezzoTests)                         Python (scripts/tests)
 DailyPick                                       release_slots
  ├ fact with today's label wins                  ├ one per day after last scheduled
  ├ two facts same day → first by id              └ never in the past
  ├ no label today → fallback cycle               find_near_duplicate
  ├ fallback stable across Jan 1                  quote_in_page
  ├ fallback stable when tomorrow's fact added    main()
  ├ empty pool → nil                              ├ 402 → exit 1 after 1 call
  └ same answer in UTC-10 and UTC+14 for          ├ 0 accepted → exit 1
    the same local date                           └ buffer full → exit 0
 FactStore.released (local-date gating)          validate_facts
 FactStore.decodeSupported                        ├ quote too long rejected
  ├ missing sourceQuote → nil                     └ duplicate id rejected
  └ schemaVersion 2 → nil
 FactPager (page budget, no truncation)
 Notification schedule: 7 ids, no duplicates
```

CI: a workflow on pull requests that runs the Python tests on Ubuntu and `xcodebuild test` on a macOS runner. The repo is public, so Actions minutes are free.

## 4. Performance

Nothing significant. `facts.json` is about 50KB now and would be about 200KB at 400 facts. Decoding off the main actor is already done. `ImageRenderer` runs only when the share sheet opens. Notifications are 7 requests.

## 5. Security and privacy

- No user data leaves the device. Notifications are local. The share card is generated locally.
- Favicons load from source sites, which reveals the user's IP to them. This is already disclosed in the review notes.
- The weekly workflow has `contents: write` and `pull-requests: write`, plus `models: read` (new). Merging its own PR is a trust decision. The validator is the only gate, so keep it strict.
- `mailto:` contains only the fact id and the user's own text.

## 6. Housekeeping before code

- Replace the 5 "reviewed by a person" claims.
- Remove the zips, `ios 2/` and `ipad/` folders, and add them to `.gitignore`.
- Fix CLAUDE.md: iOS 26.2, GitHub Models, the current view structure, and `DailyPick`.
- Delete the unused `DEEPSEEK_API_KEY` secret.
