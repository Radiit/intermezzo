# CLAUDE.md — Intermezzo Harness

> Harness file for AI agents and new engineers working on this codebase.
> Treat this as ground truth. When in doubt, verify against live source.

## What Is Intermezzo?

An iOS fact-of-the-day app built with SwiftUI. Users browse curated facts across categories
(Space & Physics, Life & Biology, History, etc.), bookmark favorites, and get a rotating
hero card on the home screen. Includes a WidgetKit extension for Home Screen widgets.

- **Target:** iOS 26.2+ (`IPHONEOS_DEPLOYMENT_TARGET`)
- **Language:** Swift, language mode 5 (`SWIFT_VERSION = 5.0`) with approachable concurrency and `MainActor` default isolation in the app target. Shared model types are marked `nonisolated`.
- **Framework:** SwiftUI (no UIKit except `UIApplication`/`UIImpactFeedbackGenerator` helpers)
- **Persistence:** UserDefaults / App Group defaults (bookmarks, collection, reminder settings, review counters); the collection is mirrored to iCloud key-value storage
- **Data:** `facts.json`, bundled and refreshed from GitHub raw (see Content Pipeline). No accounts, no analytics.

## Architecture

```
intermezzo/                    # Main app target (module `intermezzo`)
├── intermezzoApp.swift        # @main, RootTabView (Today · Explore · Saved · Search), notification + review wiring
├── models/
│   ├── BookmarkManager.swift  # Bookmarks (App Group, @Observable), counts saves for the review prompt
│   ├── CollectedFacts.swift   # App view of FactCollection (@Observable), one-time migration, iCloud KVS sync, search split
│   ├── DailyNotifications.swift # NotificationPlan (pure) + scheduling + tap handling (local only)
│   ├── PastFacts.swift        # Archive grouping by month (pure)
│   ├── ReportMistake.swift    # mailto link: radityaaydin@gmail.com, subject "false intermezzo"
│   └── ReviewPrompt.swift     # shouldPrompt(): 3rd save, once per app version (pure)
│   └── WidgetTutorial.swift   # Step copy + shouldShowCard() (pure) + installedCount() via WidgetCenter
├── views/
│   ├── TodayView.swift        # Today tab: today's fact (DailyPick), more from category, recent, Past facts
│   ├── ExploreView.swift / SavedView.swift / SearchView.swift
│   ├── FactViews.swift        # FactRow + FactDetailView (quote, check status, honesty footer, share menu)
│   ├── PastFactsView.swift    # Archive list
│   ├── WidgetTutorialView.swift # How to add the widget: guide, Today card (hides once installed), sheet
│   ├── AboutView.swift        # AI disclosure, daily reminder toggle, privacy + support links
│   ├── SplashScreenView.swift # Animated splash
│   └── Components/
│       ├── Card.swift, CardHeroComponent.swift, CardSourcesComponent.swift, DSComponents.swift
│       ├── TrustComponents.swift # SourceQuoteBlock, CheckStatusLine, HonestyFooter
│       └── ShareCardView.swift   # 360x450pt card rendered at 3x = 1080x1350 (ImageRenderer)
├── Theme/                     # DSColors, DSTokens (spacing/type/category gradients), Grain.metal
└── viewmodels/facts.json      # Content, versioned, 10 categories

intermezzoWidget/              # Widget extension target. EVERYTHING here is also compiled into the app
│                              # (except files listed as exceptions in project.pbxproj).
├── FactModel.swift            # ⚠️ CENTRAL MODEL — Fact (+ sourceQuote, checkedAt), FactStore, FactLoader, Color(hex:)
├── DailyPick.swift            # Day (calendar day, no time zone) + DailyPick.fact(for:in:), shared by app/widget/notifications
├── FactCollection.swift       # Collected fact ids (App Group). Explore/Search/Past show only these. Widget answers and saves collect too
├── WidgetState.swift          # Bookmarks, reading position, deep links, FactPager
├── facts.json                 # ⚠️ Symlink to ../intermezzo/viewmodels/facts.json
├── intermezzoWidget.swift     # Timeline provider + widgets: small/medium/large + Lock Screen (rectangular, inline)
└── WidgetIntents.swift, intermezzoWidgetBundle.swift

intermezzoTests/               # Swift Testing, hosted by the app. Run with:
                               #   xcodebuild test -project intermezzo.xcodeproj -scheme intermezzo \
                               #     -destination 'id=<simulator udid>' CODE_SIGNING_ALLOWED=NO
                               # (two iOS runtimes may be installed, so a device NAME can be ambiguous)
```

## Key Constraints

- **DO NOT** introduce UIKit dependencies — keep SwiftUI-native.
- **DO NOT** change the `facts.json` schema without updating `Fact` model + `CodingKeys` + `generate_facts.py`.
- **DO NOT** remove `.shared` singletons without providing migration path — every view references them.
- **DO NOT** modify splash screen animation timing without testing on device — simulator timing differs.
- **Design system only through DSColors** — no hardcoded hex values in views. Includes `Status.warning` / `Status.warningTint` for semantic indicators.
- **Every Fact init site must compile** — when adding optional fields with defaults, verify all `Fact(...)` call sites (mock, widget fallbacks, previews) still compile.

## Build & Run

```bash
# Open in Xcode
open intermezzo.xcodeproj

# Select scheme: "intermezzo" (main app) or "intermezzoWidgetExtension" (widget)
# Target: iOS 26.2+
# Simulator: iPhone 17 Pro (or nearest available)

# CLI build (verify before claiming done):
xcodebuild -project intermezzo.xcodeproj -scheme intermezzo \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath /tmp/intermezzo-build build
```

No external dependencies (SPM, CocoaPods, Carthage). Pure Apple frameworks only.

## How Code Is Organized — Patterns

### Data Flow
```
facts.json → FactLoader.shared (parsed at init) → all views via .shared
                                                      ↓
                                              FactRotationService.shared
                                              (wraps FactLoader, adds rotation)
                                                      ↓
                                              BookmarkManager.shared
                                              (UserDefaults-backed Set<String>)
```

### Observable Pattern
`BookmarkManager` and `FactRotationService` are `@Observable` (Swift Observation framework).
Views use `@State` or `@Environment` to react to changes. No `@Published` / Combine.

### Bookmark Flow
1. `BookmarkManager.toggleBookmark(fact)` → updates `savedIds` → `saveBookmarks()` → UserDefaults
2. `SavedView` reads `@Environment(BookmarkManager.self)` → filters `FactLoader.shared.facts`
3. Bookmark button on every Card/CardHero/CardRecent

### Today's Fact (DailyPick)
- Facts are released under a **calendar-day label**: the date part of `deliveredAt[0]` ("2026-12-01T07:00:00+08:00" → 2026-12-01). Everyone gets it at their own local midnight.
- `DailyPick.fact(for: Day, in: facts)`: the released fact labelled with that day (lowest id if several); else a stable cycle over the released pool sorted by (release day, id), indexed by days since the anchor 2026-01-01; else nil. **Never change `DailyPick.anchor`.**
- Facts with `deliveredAt: []` (backfill) are visible at once but are never "the fact of" a day and never appear in Past facts. Past facts starts at `PastFacts.launchDay` (2026-11-30), so the March and June seed batches are not listed.
- **Pins:** the fallback cycle's index depends on the pool size, and the backfill adds undated facts mid-day. So the app, widgets and notifications call `DailyPick.pinnedFact(for:in:)`, which stores the first fallback pick for each day in `DayPins` (App Group defaults, key `dailyPick.pins`, 14 days kept) and reuses it while that fact exists. A labelled fact always wins and is never pinned. `NotificationPlan.plan(..., pins:)` pins the days it schedules, so the reminder matches the widget. Use `DailyPick.fact(for:in:)` only for pure logic and tests.
- `scripts/quiz_facts.py` mirrors this pick (`upcoming_ids`, same anchor) to write questions for the next 14 days' facts first.

### Source Verification Display
- `Fact.sourceVerified`: `nil` = never checked (nothing shown), `true` = checked (✓ on the hero chip, "Checked against this page on <date>" on the detail page), `false` = could not be confirmed (⚠ badge + warning line)
- `Fact.sourceQuote` (≤ 300 chars, verbatim from `sources[0]`) and `Fact.checkedAt` (YYYY-MM-DD) come from the pipeline's checker; the detail page shows the quote under "What the source says"
- The ⚠ badge appears on `FactRow`, `Card` and `CardHeroComponent`
- Light cards use `DSColors.Status.warningTint` bg + `DSColors.Status.warning` text
- Hero card (dark bg) uses `.white` text + `DSColors.Status.warning.opacity(0.35)` bg
- `generate_facts.py` persists `sourceVerified` to `facts.json`; older facts without the key decode as `nil`

## Watch Out For

### ⚠️ Critical: Hardcoded Absolute Paths (FIXED)
`FactModel.swift` previously contained absolute paths ~line 94-108:
```swift
"/Users/radityaaydin/repos/intermezzo/intermezzoWidget/facts.json"
"/Users/radityaaydin/repos/intermezzo/intermezzo/viewmodels/facts.json"
```
These have been removed. `FactLoader` now uses bundle-fallback only (class bundle → main bundle).

**Note:** `intermezzoWidget/facts.json` is a **symlink** to `../intermezzo/viewmodels/facts.json` — they are the same file, not duplicates.

### ⚠️ Model Location: Widget Target
`FactModel.swift` (Fact, FactLoader, all models) lives in `intermezzoWidget/`,
not in `intermezzo/models/`. The main app accesses models from the widget target.
This works because both targets are in the same Xcode project, but it's unconventional.

### ⚠️ Two Color(hex:) Implementations — Different Purposes
- `DSColors.swift` — `UIColor(hex:)` via trait-collection closure → adaptive dark/light mode colors. **Keep this path** — it's the adaptive design system mechanism.
- `FactModel.swift` — `Color(hex:)` direct on SwiftUI Color. Used by `Fact.color` and `GenreComponent`. **Fixed:** default fallback was buggy (invisible near-white); now falls back to opaque black.

These serve different purposes (adaptive system colors vs static hex lookup). Do not unify them naively — adaptive colors require the trait-collection mechanism.

### ⚠️ Codable + Default Values → Explicit CodingKeys Required
When adding a stored property with a default value to a `Codable` struct, Swift emits:
> Set the initial value via the initializer or explicitly define a CodingKeys enum

Always add the explicit enum:
```swift
enum CodingKeys: String, CodingKey {
    case id, categoryId, topic, fact, deliveredAt, count, sources, sourceVerified
}
```
Optional fields with defaults decode as the default when the JSON key is missing.

### ⚠️ Force-Unwrap + Guard-Let = Compile Error
Never do both on the same value:
```swift
// ❌ BROKEN: ! makes it non-optional, then guard-let fails
private static let url = URL(string: "...")!
// ...later...
guard let url = Self.url else { return }  // error: must have Optional type

// ✅ FIX: remove !, let guard-let handle nil
private static let url = URL(string: "...")
guard let url = Self.url else { return }
```

### ⚠️ SplashScreenView: 16 @State Variables
Massive surface area for state bugs. If you modify animations, test the full
sequence: glasses → eyes → pupils → bridge → arms → mouth → star → blink → breath.
Consider extracting an `AnimationPhase` enum with a state machine.

**Animation timeline** (mapped by harness audit):
- 0.0s: `.onAppear` → `startAnimations()`
- 0.1s: Left glasses opacity + draw-in
- 0.2s: Right glasses opacity + draw-in
- 0.45s: Eyes spring-in (`.interpolatingSpring`)
- 0.55s: Bridge + pupils fade-in
- 0.6s: Arms fade-in
- 0.7s: Mouth slide-up (offset 20→0)
- 0.85s: Star fade-in
- 1.2s: Star scale pulse starts (`.repeatForever`)
- 1.5s: Blink cycle + breath cycle begin

**Proposed refactor:** Replace all 16 vars with:
```swift
enum AnimationPhase {
    case intro(phase: IntroPhase, startedAt: Date)
    case idle(startedAt: Date)
    enum IntroPhase: CaseIterable {
        case glassesLeft, glassesRight, eyes, bridgeAndPupils, arms, mouth, star
    }
}
```
**Risks if refactoring:** (1) `.interpolatingSpring` fidelity must be preserved,
(2) breath/blink use staggered dispatch timers — must be reimplemented as elapsed-time
computed values, (3) `blinkScale` is Y-axis-only squash — must preserve single-axis constraint.

### ⚠️ Widget Views Bypass Design System
`intermezzoWidget.swift` hardcodes `Color(red: 0.42, green: 0.36, blue: 0.91)` for accent colors
instead of using `DSColors.Accent.primary`. This will drift from the app's design system over time.

### Tests
- Swift: `intermezzoTests` (88 tests): `Day`, `DailyPick`, fact decoding, `NotificationPlan`, `PastFacts`, `ReviewPrompt`, `ReportMistake`, `WidgetTutorial`, share-card rendering. Pure logic lives in `nonisolated` types so it tests without UI. Set `TEST_RUNNER_SHARECARD_OUT=<dir>` to dump the rendered share-card PNGs for inspection.
- Python: `python -m unittest discover -s scripts/tests -t scripts` (44 tests, stdlib + openai). Runs in `facts.yml` and `facts-validate.yml`.
- `.github/workflows/app-tests.yml` runs the Swift tests on macOS twice: on the newest iPhone simulator and on an iOS 18 one (the macOS 15 image, with Xcode 26 selected).
- Not covered: widget timeline (needs a device), UI layout, notification delivery.

### ⚠️ Singleton-Heavy Architecture
`FactLoader.shared`, `FactRotationService.shared`, and `BookmarkManager.shared` are the only
access points for core services. This makes unit testing impossible without modifying
singletons. `FactRotationService` uses an internal `Timer` — can't test without waiting
real 30-second intervals. Consider constructor injection or `@Environment` when adding tests.

## Verification Gates

**Never claim "done" without running the build.** Build failures from known toolchain bugs
must be documented, not dismissed as "all good."

0. **Build verification** — run `xcodebuild` (see Build & Run section). If `exec_shell` is unavailable, say so — do not skip.
1. **Zero errors from our code** — grep errors excluding known Xcode 26 beta false positives:
   - `PreviewsMacros.Common` / `external macro implementation type` in widget previews
2. **Zero warnings** — no warnings from files we touched (CodingKeys, unused vars, etc.)
3. **All Fact init sites compile** — `Fact(...)` calls in mock, widget fallbacks, previews — optional fields with defaults must not break
4. **Home tab** — hero card rotates, genre chips filter, pull-to-refresh works
5. **Saved tab** — bookmark/unbookmark persists across app restarts
6. **All Facts** — search filters correctly, empty state shows
7. **Widget** — appears on Home Screen, shows facts, rotates
8. **Splash** — animates fully without visual glitches
9. **Dark mode** — all text visible, all surfaces distinct
10. **No console errors** — check Xcode console for JSON decode failures, bundle misses

## Design System Quick Reference

| Token | Use |
|-------|-----|
| `DSColors.Background.primary` | Full-screen backgrounds |
| `DSColors.Surface.primary` | Cards, sheets |
| `DSColors.Surface.secondary` | Chips, tags, icon buttons |
| `DSColors.Text.primary` | Body, headlines — contrast ≥ 15:1 |
| `DSColors.Text.secondary` | Labels, metadata — contrast ≥ 5:1 |
| `DSColors.Accent.primary` | Interactive elements, active states |
| `DSColors.Accent.tint` | Tinted backgrounds behind accent |
| `DSColors.Accent2.primary` | Orange: secondary highlights |
| `DSColors.Accent3.primary` | Green: nature/science cards |
| `DSColors.Status.warning` | Unverified badge text |
| `DSColors.Status.warningTint` | Unverified badge background (light cards) |

All colors are adaptive (light/dark). WCAG AA compliant.

## Git Hygiene

```bash
# Before committing:
git status                    # No unexpected files
# Ensure .deepseek/ and *.zip are in .gitignore (check before each session)
```

## Content Pipeline (Automated Facts)

Facts are auto-generated weekly via GitHub Actions — no manual editing needed.

```
GitHub Actions: facts.yml (mode = weekly | backfill | recheck)
  ├── weekly   Mon 00:00 UTC: 7 facts, one released per day (future deliveredAt)
  ├── quiz     daily 00:30 UTC, first after the Worker's call cap resets: questions for facts without one
  ├── backfill daily 06:00 UTC until 150 facts (--until-total), or manual: N facts with deliveredAt [] (visible at once)
  └── recheck  1st of month 02:00 UTC: re-verify sources not checked in 90 days
        scripts/generate_facts.py | scripts/recheck_facts.py
          ├── model: any OpenAI-compatible free tier, FACTS_PROVIDER = cloudflare (in use) | gemini | groq | github
          ├── draft → near-duplicate check → fact-check (the cited page must contain the
          │   model's verbatim quote) → sets sourceVerified, sourceQuote, checkedAt
          └── fatal exit on 401/402/403/404, 3 rate limits, 0 accepted facts, non-chat reply
        scripts/validate_facts.py  (the only gate: there is NO human review)
        create-pull-request → gh pr merge --squash
              │
              ▼
  GitHub raw: raw.githubusercontent.com/Radiit/intermezzo/main/intermezzo/viewmodels/facts.json
              │
              ▼
  iOS app (launch, foreground ≥ 6h) + widget (≥ 24h): FactStore.fetchRemote (ETag, schemaVersion gate)
      → App Group + Documents → FactLoader → DailyPick → UI / widget / notifications
```

**Honesty rule:** facts are AI-drafted and checked automatically, never "reviewed by a person". Keep every user-facing string consistent with that (About, detail footer, store description, privacy page, review notes).

**Remote URL:** `https://raw.githubusercontent.com/Radiit/intermezzo/main/intermezzo/viewmodels/facts.json`
(DEBUG builds can override it: `defaults write it-is.intermezzo FactsRemoteURL http://localhost:8000/facts.json`, with a higher `version`.)
(DEBUG builds can also fake the widget count for the tutorial: `defaults write it-is.intermezzo WidgetInstalledCountOverride -int 0`. The tutorial state is `widgetTutorial.dismissed` (set permanently once a widget exists or a widget tap opens the app) and `widgetTutorial.autoShown`.)

**Local test:** `FACTS_API_KEY=... ./scripts/test_generate.sh` (needs `pip install -r scripts/requirements.txt`)

**Repo settings (Actions):** secret `FACTS_API_KEY`, variables `FACTS_PROVIDER` (`cloudflare`), `FACTS_BASE_URL` (the Worker, `https://intermezzo-llm.radityaaydin.workers.dev/v1`) and optional `FACTS_MODEL`. The Worker is `cloudflare/llm-worker` (deploy notes in its README); its secret `SHARED_SECRET` equals `FACTS_API_KEY`. The old `DEEPSEEK_API_KEY` secret is unused and can be deleted.

**App Group:** `group.app.intermezzo` (must be enabled in both targets' capabilities)

**Python compat:** `generate_facts.py` targets Python 3.9+ (macOS default). Use `Optional[dict]` not `dict | None`.

## Related Resources

- Design system: `intermezzo/Theme/DSColors.swift` (fully documented with contrast ratios + semantic colors)
- Data schema: `intermezzo/viewmodels/facts.json` (versioned, 10 categories, `sourceVerified: Bool?` per fact)
- Widget configuration: `intermezzoWidget/intermezzoWidget.swift` (TimelineProvider, 30-min rotation)
- Content pipeline: `scripts/generate_facts.py` + `.github/workflows/facts.yml`
- Session history: `CHECKPOINT.md` (manual steps, pending tasks, architecture decisions)