# Epic: Intermezzo v1.0 trust-first launch

Stage 3 (gstack `spec`). Source: [02-ceo-review.md](02-ceo-review.md), [02b-eng-review.md](02b-eng-review.md), [02c-design-review.md](02c-design-review.md). Autonomous answers: [ASSUMPTIONS.md](ASSUMPTIONS.md).
Flags: dedupe=skipped (no issue filed), gate=skipped (autonomous run), audit=OFF, execute=OFF (user reviews before code).
Verified against the repo on 2026-11-28, branch `design/ui-refine` at `94eac5d`.

## Context

Intermezzo is a finished-looking iOS app (Today, Explore, Saved, Search, and a Home Screen widget). It is not ready to be worth downloading, for three reasons:
- it has only 46 facts and repeats them,
- its content pipeline has never run on schedule,
- its trust claim ("reviewed by a person") is false.

The category is crowded, and users complain about repeats and wrong facts. Intermezzo's wedge is trust: every fact shows the line from its source that backs it up, says honestly that it was AI-drafted and can be wrong, and offers a way to report mistakes.

**Who is affected:** iPhone users who install a daily-fact widget (A2), and the solo developer, who needs the content to keep flowing at zero cost.

**Done means:** the app ships to the App Store with at least 150 facts, no repeat in its first 150 days, honest copy, the trust layer, and a working free pipeline. The App Review checklist (issue #10) must pass.

## Current state (verified)

| Area | State | Evidence |
|---|---|---|
| Fact pool | 46 facts, last release 2026-06-23; life sciences 9, technology 2 | `intermezzo/viewmodels/facts.json` |
| Daily pick | `(dayOfYear - 1) % count` over released facts: repeats every 46 days, jumps when `count` changes, resets on Jan 1 | `intermezzoWidget/WidgetState.swift:73` |
| Release gating | by instant (`releaseDate <= now`), 07:00 WITA | `FactModel.swift:163`, `generate_facts.py:62` |
| Pipeline | on `main` since 2026-11-27; DeepSeek 402 on all calls; switched to GitHub Models in this session, **uncommitted** | `.github/workflows/facts.yml`, `scripts/generate_facts.py` |
| Source check | `fact_check()` returns a verbatim quote, then it is discarded | `generate_facts.py:255` |
| `sourceVerified` | `nil` on all 46 facts | `facts.json` |
| Trust copy | "reviewed by a person" in 5 user-facing places | `AboutView.swift:35`, `FactViews.swift:137`, `fastlane/metadata/en-US/description.txt:7`, `fastlane/metadata/review_information/notes.txt:20`, `docs/privacy.md:27` |
| Contact | no email anywhere; mistakes go to GitHub Issues | `docs/support.md` |
| Widget families | small, medium, large | `intermezzoWidget.swift:487` |
| Notifications, review prompt | none | grep |
| Tests, app CI | none | repo |
| Deployment target | iOS 26.2 (CLAUDE.md says 18) | `project.pbxproj:317` |
| Repo hygiene | ~44MB of zips, `ios 2/`, `ipad/` untracked | `git status` |

## Child issues

| # | Title | Priority | Effort (human / CC) | Depends on |
|---|---|---|---|---|
| 0 | Honest copy and repo cleanup | Critical | 2h / 15m | — |
| 1 | Pipeline: free model, quotes, auto-merge, backfill mode | Critical | 6h / 45m | — |
| 2 | `DailyPick`: release by local day, no repeats, test target + CI | Critical | 6h / 45m | — |
| 3 | Content: re-check 46 facts, backfill to 150 | Critical | 1h hands-on + 2–4 days of runs | 1 |
| 4 | Trust layer in the app (quote, checked date, report mistake) | High | 5h / 40m | 1, 2 |
| 5 | Opt-in daily notification | High | 5h / 40m | 2 |
| 6 | Lock Screen widget | High | 3h / 20m | 2 |
| 7 | Share card image | Medium | 4h / 30m | — |
| 8 | Past-facts archive | Medium | 3h / 20m | 2 |
| 9 | Review prompt after 3rd save | Medium | 1h / 10m | — |
| 10 | Launch checklist and App Review submission | Critical | 4h (device, recording) | all |

## Dependency graph

```
#0 Honest copy ───────────────────────────────────────────────┐
#1 Pipeline ──┬──> #3 Content backfill (runs over days) ──────┤
              └──> #4 Trust layer <── #2 ─┐                   │
#2 DailyPick ──┬──> #5 Notification       │                   ├──> #10 Launch
               ├──> #6 Lock Screen        │                   │
               └──> #8 Archive ───────────┘                   │
#7 Share card (independent) ──────────────────────────────────┤
#9 Review prompt (independent) ───────────────────────────────┘
```

## Sequencing rationale

- **#0 first.** Shipping a false claim is the only item here that could get the app rejected or make it look dishonest, and it takes minutes.
- **#1 before #3.** The backfill takes calendar days because of free-tier limits (A6), so the pipeline must be live early. Content is the long pole.
- **#2 before #4, #5, #6 and #8.** All four read "today's fact"; building them on the broken index means rewriting them.
- **#7 and #9** have no dependencies and can be done in any gap.
- **#10 last.** The screenshots and the recording must show the finished trust layer.

---

## #0 Honest copy and repo cleanup

**Why:** the app and store page say facts are "reviewed by a person". The user decided there will be no human review, so the claim is false.

**Change:** replace the copy exactly as follows (text from [02c-design-review.md](02c-design-review.md)).

| File | New text |
|---|---|
| `intermezzo/views/FactViews.swift:137` | "AI-drafted and checked automatically. It can still be wrong — tap a source to see for yourself." |
| `intermezzo/views/AboutView.swift:35` | "Facts are drafted with AI, then checked automatically against the source they cite. The checker can miss things, so every fact links its sources. Spotted a mistake? Report it and we'll fix or remove it." |
| `fastlane/metadata/en-US/description.txt:7` | "Each fact links the articles and papers it comes from. Facts are drafted with AI and automatically checked against their sources, and every fact shows the line from the source that backs it up." |
| `docs/privacy.md:27` | same as About |
| `fastlane/metadata/review_information/notes.txt:20` | "AI: facts are drafted offline with an AI model on GitHub Models and checked automatically against their cited source. There is no human review. The app itself makes no AI requests and sends no user data to any AI service." |
| `scripts/generate_facts.py:17`, `.github/workflows/facts.yml:3` | comments: "auto-merged after validation; no human review" |

Cleanup:
- Delete `intermezzo-ios-ipad-20261127-2222.zip`, `intermezzo-ios-iphone-20261127-2218.zip`, `ios 2/` and `ipad/` after confirming with the user that they are export copies.
- Add `*.zip` to `.gitignore`.
- Update CLAUDE.md: iOS 26.2, GitHub Models, `DailyPick`, the current view files (`TodayView`, `ExploreView`, `SearchView`, `FactViews`, `AboutView`), and drop the stale `HomeView` and `SplashDisplayView` entries.
- Fix `USER_AGENT` in `generate_facts.py:72` to `github.com/Radiit/intermezzo`.

**Acceptance criteria**
1. `grep -rIn "reviewed by" intermezzo intermezzoWidget fastlane docs` returns 0 lines.
2. `git status` shows no `.zip`, `ios 2/` or `ipad/` entries.
3. The CLAUDE.md "Target" line says iOS 26.2.

**Rollback:** revert the commit.

---

## #1 Pipeline: free model, quotes, auto-merge, backfill mode

**Already done in this session (uncommitted):** GitHub Models client (`openai/gpt-4.1-mini`, `FACTS_MODEL` override), `models: read` permission, `GITHUB_TOKEN` env, and fatal exits on 401/402/403/404, on 3 rate limits, and on 0 accepted facts.

**Remaining changes**

1. **Keep the evidence.** In `main()`, after a successful check, set:
   - `fact["sourceQuote"] = quote` (the verified quote from `fact_check()`, trimmed, at most 300 characters; if longer, cut at the last word boundary before 297 characters and add "…").
   - `fact["checkedAt"] = <UTC date "YYYY-MM-DD">`.
   - Unverified facts kept with `ALLOW_UNVERIFIED=1` get `sourceVerified: false`, `checkedAt`, and no `sourceQuote`.
2. **Backfill mode.** Add a `--backfill N` argument (argparse, 1 ≤ N ≤ 50):
   - It ignores the 14-day buffer check.
   - It sets `MAX_ATTEMPTS = N * 3`.
   - It gives accepted facts `deliveredAt: []` (visible at once, never a dated fact of the day; A19).
   - It keeps the "fewest facts first" category order.
3. **Re-check script.** New `scripts/recheck_facts.py` that imports `fact_check`, `fetch_page_text`, `quote_in_page` and the client setup from `generate_facts`. For every fact whose `checkedAt` is missing or older than 90 days (at most 40 per run, oldest first), it runs `fact_check()` and writes `sourceVerified`, `sourceQuote` (when verified) and `checkedAt`. It never deletes facts; it prints a table of failures for the PR body. It uses the same fatal-error rules as the generator.
4. **Workflow.** In `.github/workflows/facts.yml`:
   - `workflow_dispatch` inputs: `mode` (choice: `weekly`, `backfill`, `recheck`; default `weekly`) and `count` (number, default 20, used by backfill).
   - The generate step runs `python scripts/generate_facts.py`, `python scripts/generate_facts.py --backfill ${{ inputs.count }}` or `python scripts/recheck_facts.py` according to `mode`. Schedule runs use `weekly`.
   - Re-check runs also open the PR when facts changed, using the `changed` output.
   - New step after "Open or update review PR", when a PR was created or updated: `gh pr merge ${{ steps.cpr.outputs.pull-request-number }} --squash --delete-branch` with `GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}`. Give the PR step `id: cpr`.
   - Add a monthly schedule `0 2 1 * *` that runs `recheck`.
5. **Validator.** In `scripts/validate_facts.py`, add rules:
   - `sourceQuote`, when present: a non-empty string of at most 300 characters.
   - `checkedAt`, when present: matches `^\d{4}-\d{2}-\d{2}$`.
   - `deliveredAt` may be an empty list (it already is allowed; keep it).
6. **Python tests.** Stdlib `unittest` in `scripts/tests/`:
   - `test_release_slots.py` (3): one slot per day after the last scheduled fact; never before tomorrow; no slots for count 0.
   - `test_quote.py` (3): exact match, whitespace and case differences, a missing quote is rejected.
   - `test_main_errors.py` (3): fake 402 → exit 1 after 1 call; all candidates rejected → exit 1; buffer full → exit 0 with `new_count=0`.
   - `test_validate.py` (3): quote over 300 rejected; bad `checkedAt` rejected; empty `deliveredAt` accepted.
   - Add `python -m unittest discover scripts/tests` as a step in `facts-validate.yml`.

**JSON shape after this issue (additive; `schemaVersion` stays 1)**

```json
{
  "id": "first-computer-bug",
  "categoryId": "technology-computing",
  "topic": "Computing History",
  "fact": "The first computer \"bug\" was literal. ...",
  "deliveredAt": ["2026-12-01T07:00:00+08:00"],
  "count": 1,
  "sources": [{ "url": "...", "domain": "americanhistory.si.edu", "faviconUrl": "...", "publicationName": "...", "publicationYear": null }],
  "sourceVerified": true,
  "sourceQuote": "found an actual moth trapped in a relay and taped it into the logbook",
  "checkedAt": "2026-11-28"
}
```

**Acceptance criteria**
1. A manual `weekly` run on `main` produces at least 1 fact, opens a PR, and merges it, with the run green.
2. Every fact added by that run has `sourceQuote` and `checkedAt`.
3. A `backfill` run with `count: 10` adds facts with `deliveredAt: []`.
4. A `recheck` run updates at most 40 facts and never removes one.
5. `python -m unittest discover scripts/tests` passes 12 tests.
6. With an invalid model name (`FACTS_MODEL=nope/nope`), the run fails red after 1 API call.

**Rollback:** revert the commits. A bad merged batch is reverted by reverting its squash commit on `main`; apps pick up the reverted file on their next fetch (version must still increase, so the revert commit bumps `version` by hand).

---

## #2 `DailyPick`: release by local day, no repeats

**Root cause:** the pick indexes a list whose length changes every day and resets on January 1. Release gating uses an instant in UTC+8, so "today" differs by time zone.

**Design**

New file `intermezzoWidget/DailyPick.swift`, compiled into both targets:

```swift
/// A calendar day with no time zone: the label a fact is released under.
public nonisolated struct Day: Comparable, Hashable, Sendable {
    public let year: Int, month: Int, day: Int
    /// Parses the first 10 characters of an ISO 8601 string ("2026-12-01T07:00:00+08:00" → 2026-12-01).
    public init?(isoPrefix: String)
    /// The user's local day for `date`.
    public init(_ date: Date, calendar: Calendar)
    public static func < (a: Day, b: Day) -> Bool
}

public nonisolated enum DailyPick {
    /// Fixed anchor for the fallback cycle. Never change it after release.
    public static let anchor = Day(year: 2026, month: 1, day: 1)

    /// Earliest release label of a fact. nil = no deliveredAt = always released, never "of the day".
    public static func releaseDay(_ fact: Fact) -> Day?

    /// Facts whose releaseDay is on or before `today` (or nil), in file order.
    public static func released(_ facts: [Fact], today: Day) -> [Fact]

    /// Today's fact:
    /// 1. the released fact whose releaseDay == today (lowest id if several), else
    /// 2. pool = released facts sorted by (releaseDay ?? .distantPast, id);
    ///    pool[daysBetween(anchor, today) mod pool.count], else
    /// 3. nil when nothing is released.
    public static func fact(for today: Day, in facts: [Fact]) -> Fact?

    /// Same as `fact(for:in:)`, ignoring the release filter for future days (notifications).
    public static func scheduledFact(for day: Day, in allFacts: [Fact]) -> Fact?
}
```

`daysBetween` uses a Gregorian calendar in UTC on `DateComponents` built from the two `Day`s, so it never depends on the device's time zone. Negative values are wrapped with `((n % c) + c) % c`.

**Call-site changes**

| File | Change |
|---|---|
| `intermezzoWidget/WidgetState.swift:73` | delete `dailyIndex` |
| `intermezzoWidget/FactModel.swift:163` | `FactStore.released` delegates to `DailyPick.released(today: Day(.now, calendar: .current))`; `nextRelease` is removed |
| `intermezzoWidget/FactModel.swift:330` | `refreshReleasedFacts` uses the local-day version |
| `intermezzoWidget/intermezzoWidget.swift:91–106` | pick with `DailyPick.fact`; timeline policy `.after(next local midnight)`; drop the `nextRelease` branch |
| `intermezzo/views/TodayView.swift:12` | `todaysFact` uses `DailyPick.fact` |
| `intermezzo/views/FactViews.swift:110` | the detail header shows the release day (as `Day`) only when it is not nil |

**Test target:** add an `intermezzoTests` target (Swift Testing, hosted by the app) to `intermezzo.xcodeproj`.

**CI:** new `.github/workflows/app-tests.yml` on pull requests and pushes to `main`: `macos-latest`, `xcodebuild test -project intermezzo.xcodeproj -scheme intermezzo -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`. Pin the simulator name to whatever the runner image provides; verify it on the first run.

**Acceptance criteria**
1. With facts labelled 2026-12-01 and 2026-12-02, `fact(for: 2026-12-01)` returns the first one and `fact(for: 2026-12-02)` returns the second, in both `TimeZone(identifier: "Pacific/Honolulu")` and `TimeZone(identifier: "Pacific/Kiritimati")` calendars.
2. With no labelled fact today, the fallback result for 2026-12-31 and 2027-01-01 differs, and neither resets to index 0.
3. With a pool of 150 undated facts, 150 consecutive days return 150 different facts.
4. Adding a fact labelled tomorrow does not change today's result.
5. An empty input returns nil.
6. The app's Today hero and the widget show the same fact id on the same device on the same day (manual check, on device).
7. `xcodebuild test` passes in CI.

**Rollback:** revert the commit. There is no data migration; the old and new logic read the same file.

---

## #3 Content: re-check 46 facts, backfill to 150

**Steps**
1. Run `recheck` once (46 facts, in two runs of at most 40 each).
2. Review the failures table. For each failed fact, either keep it with `sourceVerified: false` (the app shows the warning) or move it to `removed` with a reason.
3. Run `backfill` with `count: 20` until at least 150 facts exist, one run per day while within the free limits.
4. Category floor: at least 12 facts in each of the 10 categories (the generator already favors the smallest categories).

**Acceptance criteria**
1. `facts.json` has at least 150 released facts on launch day.
2. Every category has at least 12 facts.
3. At least 90% of facts have `sourceVerified: true` and a `sourceQuote`.
4. No fact without `checkedAt`.

**Risk:** free-tier limits are unknown for 2026 (A6, blocking). Measure after the first backfill run: note the number of requests until the first 429, and plan the remaining days from that.

---

## #4 Trust layer in the app

**Model (`intermezzoWidget/FactModel.swift`)**
- Add `public var sourceQuote: String? = nil` and `public var checkedAt: String? = nil` to `Fact`, and both to `CodingKeys`.
- Add a computed `checkedDay: Day?` (from `checkedAt`).
- Check every init site compiles: `Fact.mock` (`FactModel.swift:425`), `fallbackFact` (`intermezzoWidget.swift:24`), the fallback at `intermezzoWidget.swift:78`, and the preview fallback at `intermezzoWidget.swift:495`.

**Detail page (`intermezzo/views/FactViews.swift`)**, in this order under the fact text:
1. "What the source says" block, only when `sourceQuote != nil`. Show the quote in curly quotes, then "— <domain> ↗", which opens `sources[0].url`.
2. Status line:
   - `sourceVerified == true`: "✓ Checked against this page on <checkedAt, medium date style>" in `DSColors.Text.secondary`.
   - `== false`: "We couldn't confirm this against the source." in `DSColors.Status.warning`. This replaces the label at `FactViews.swift:125–130`.
   - `nil`: no line.
3. The existing Sources list. In `CardSourcesComponent`, drop "n.d." when `publicationYear` is nil.
4. The honesty line (from #0).
5. A "Report a mistake" text button: `mailto:<CONTACT>?subject=Mistake in fact <id>&body=<fact text>%0A%0AWhat's wrong:`, percent-encoded. `<CONTACT>` is **blocking unknown A12**. If the user picks GitHub Issues instead, use `https://github.com/Radiit/intermezzo/issues/new?title=...&body=...`.

**Today hero (`CardHeroComponent.swift`):** when `sourceVerified == true`, show "✓" before "N sources" in the chip.

**Acceptance criteria**
1. A fact with `sourceQuote` shows the quote block; a fact without one shows none, and no empty space.
2. The three `sourceVerified` states render the three status lines above (snapshot or manual check in light and dark mode).
3. "n.d." never appears.
4. "Report a mistake" opens Mail with the fact id in the subject.
5. VoiceOver reads the quote block as one element: "What the source says: <quote>, from <domain>".
6. Every `Fact(...)` init site compiles with no new warnings.

---

## #5 Opt-in daily notification

**Files:** new `intermezzo/models/DailyNotifications.swift` (`@MainActor` `enum` with static functions); `AboutView.swift` gets a "Daily fact" section.

**Behavior**
- `@AppStorage("dailyNotification.enabled") = false` and `@AppStorage("dailyNotification.minutes") = 480` (08:00).
- Turning the toggle on calls `UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])`. On denial, set enabled back to false and show "Notifications are off for Intermezzo. Turn them on in Settings." with a link to `UIApplication.openNotificationSettingsURLString` (via `openURL`).
- `reschedule()`: remove every pending request whose id starts with `daily-`. If enabled, add 7 requests:
  - id `daily-YYYY-MM-DD`
  - `UNCalendarNotificationTrigger` with the day and time, `repeats: false`
  - title: the category name
  - body: `hookAndBody.hook ?? String(fact.prefix(120))`
  - `userInfo["url"] = "intermezzo://fact/<id>"`
  - The fact comes from `DailyPick.scheduledFact(for:in:)` over all facts, including future ones. Skip a day that returns nil.
- Call `reschedule()` on: toggle change, time change, `scenePhase == .active`, and after `FactLoader` applies new data.
- Tapping a notification opens the deep link. Add a `UNUserNotificationCenterDelegate` set in `intermezzoApp`, which hands the URL to the existing `onOpenURL` path.

**Acceptance criteria**
1. With the toggle on, `getPendingNotificationRequests` returns exactly 7 `daily-` ids for the next 7 local days.
2. Toggling twice leaves 7, not 14.
3. When a fact is removed from `facts.json`, the next reschedule no longer references its id.
4. Permission is never requested before the toggle is turned on.
5. Tapping the notification opens that fact's detail page.

---

## #6 Lock Screen widget

- `intermezzoWidget.swift:487`: add `.accessoryRectangular` and `.accessoryInline`.
- Rectangular: the category name in `.caption2` small caps, then the hook in up to 3 lines. Inline: the hook only.
- Both use `DailyPick.fact`. No buttons and no paging. `widgetURL` points to `intermezzo://fact/<id>`.

**Acceptance criteria**
1. Both families appear in the Lock Screen widget gallery.
2. They show the same fact id as the Home Screen widget.
3. Text stays legible in the system's monochrome rendering (manual check on device).

---

## #7 Share card image

- New `intermezzo/views/Components/ShareCardView.swift`, at 1080×1350 points rendered at scale 1. It contains: category name, hook (large serif), body (clamps to fit, ending with "…" at a word boundary), "Source: <domain>", and the app mark with "Intermezzo".
- Background: `DitherMesh(color: fact.color)`. If `ImageRenderer` returns an image without the shader effect (test on device, A18), use `fact.color` as a flat fill. Decide once and remove the other path.
- `FactViews.swift:150`: replace the `ShareLink` with one that shares a `Transferable` struct exporting a PNG (`ImageRenderer(content:).uiImage`, rendered lazily) plus `shareText` as a fallback.

**Acceptance criteria**
1. Sharing to Photos saves a 1080×1350 PNG.
2. The longest fact in `facts.json` renders without overflowing the card.
3. If rendering fails, the share sheet still offers the text.
4. Rendering happens only after the Share button is tapped.

---

## #8 Past-facts archive

- `TodayView.swift`: add a "Past facts" row (a `NavigationLink`) at the bottom of the stack.
- New `intermezzo/views/PastFactsView.swift`: a `List` of released facts with a non-nil `releaseDay` before today, newest first, in sections by month ("November 2026"). Each row uses `FactRow` with the day ("Thu 26") as a leading caption.
- Empty state: `ContentUnavailableView("No Past Facts Yet", systemImage: "calendar", description: Text("Past facts appear here, one a day."))`.

**Acceptance criteria**
1. Undated (backfilled) facts never appear in the list.
2. Today's fact does not appear in the list.
3. Sections are ordered newest month first.

---

## #9 Review prompt after the 3rd save

- In `BookmarkManager.toggleBookmark`, count saves in `@AppStorage("review.saveCount")`.
- When the count reaches 3 and `@AppStorage("review.promptedVersion") != CFBundleShortVersionString`, call `requestReview()` (from `@Environment(\.requestReview)`, read in the view that saves) 1 second after the save, then store the version.

**Acceptance criteria**
1. The prompt is requested at most once per app version.
2. It never fires on unsave.

---

## #10 Launch checklist

1. Builds pass with zero warnings in touched files: `xcodebuild` (CLAUDE.md gates 0–3).
2. TestFlight build sent to the first cohort (**blocking unknown A3**: who?). Run it for at least 7 days and fix anything reported.
3. A screen recording on a physical iPhone, with its link pasted into `notes.txt` in place of `<PASTE RECORDING LINK HERE>`.
4. Screenshots re-captured to show the trust layer (`marketing/raw/iphone/03-detail.png`) and regenerated through `marketing/screenshots`.
5. App Privacy questionnaire: "Data Not Collected".
6. Support URL has a working contact method (A12).
7. The `DEEPSEEK_API_KEY` repo secret deleted.
8. Submit.

**Success after launch (A15)**, read from App Store Connect at day 30:
- installs,
- rating average and count,
- day-7 retention from App Analytics (opt-in data only).

No analytics SDK.

---

## Testing plan (whole epic)

| Layer | What | Count |
|---|---|---|
| Unit (Swift) | `Day`, `DailyPick` (#2), decode with and without `sourceQuote` (#4), notification ids (#5) | +14 |
| Unit (Python) | release slots, quote matching, fatal exits, validator rules (#1) | +12 |
| Integration | manual `weekly`, `backfill` and `recheck` runs in Actions (#1, #3) | 3 runs |
| Device (manual) | widget and app show the same fact; Lock Screen; notification tap; share to Photos; dark mode; Dynamic Type XXXL | 6 checks |

## Rollback plan (whole epic)

- App changes are per issue and revert cleanly; there is no on-device data migration.
- Additive JSON fields are ignored by old builds.
- A bad content batch is reverted on `main`, with `version` bumped.

## Out of scope

- Widget topic picker, Indonesian localization (deferred by the user).
- Paid tier or tip jar (revisit after launch).
- Apple Watch, iCloud sync, curated packs.
- Analytics or crash SDKs.
- Rewriting singletons for dependency injection (tests target pure functions instead).
- Redesigning Explore, Saved or Search; onboarding screens; app icon or splash work.

## Files reference

| File | Issues |
|---|---|
| `intermezzoWidget/DailyPick.swift` (new) | #2 |
| `intermezzoWidget/WidgetState.swift:73` | #2 |
| `intermezzoWidget/FactModel.swift:31–52, 163–170, 330, 425` | #2, #4 |
| `intermezzoWidget/intermezzoWidget.swift:24, 78, 91–106, 487, 495` | #2, #4, #6 |
| `intermezzo/views/TodayView.swift` | #2, #8 |
| `intermezzo/views/FactViews.swift:110, 125–137, 150` | #0, #4, #7 |
| `intermezzo/views/Components/CardHeroComponent.swift` | #4 |
| `intermezzo/views/Components/CardSourcesComponent.swift` | #4 |
| `intermezzo/views/Components/ShareCardView.swift` (new) | #7 |
| `intermezzo/views/PastFactsView.swift` (new) | #8 |
| `intermezzo/views/AboutView.swift:35` | #0, #5 |
| `intermezzo/models/DailyNotifications.swift` (new) | #5 |
| `intermezzo/models/BookmarkManager.swift` | #9 |
| `intermezzo/intermezzoApp.swift` | #5 |
| `intermezzoTests/` (new target) | #2, #4, #5 |
| `scripts/generate_facts.py` | #0, #1 |
| `scripts/recheck_facts.py` (new) | #1 |
| `scripts/validate_facts.py` | #1 |
| `scripts/tests/` (new) | #1 |
| `.github/workflows/facts.yml` | #0, #1 |
| `.github/workflows/facts-validate.yml` | #1 |
| `.github/workflows/app-tests.yml` (new) | #2 |
| `fastlane/metadata/en-US/description.txt`, `fastlane/metadata/review_information/notes.txt`, `docs/privacy.md`, `docs/support.md` | #0, #4, #10 |
| `CLAUDE.md`, `.gitignore` | #0 |

## Definition of done

1. Child issues #0–#10 meet every acceptance criterion above.
2. At least 150 released facts, with at least 12 per category, on launch day.
3. 26 or more automated tests pass in CI.
4. The app is submitted to App Review.

## Effort total

Code: about 40h for a human, about 4–5h with Claude Code. Content backfill: 2–4 calendar days of runs. TestFlight: at least 7 days. A realistic submission date is 2–3 weeks out.

SEMANTIC_REVIEW: clean
