# CLAUDE.md — Intermezzo Harness

> Harness file for AI agents and new engineers working on this codebase.
> Treat this as ground truth. When in doubt, verify against live source.

## What Is Intermezzo?

An iOS fact-of-the-day app built with SwiftUI. Users browse curated facts across categories
(Space & Physics, Life & Biology, History, etc.), bookmark favorites, and get a rotating
hero card on the home screen. Includes a WidgetKit extension for Home Screen widgets.

- **Target:** iOS 18+
- **Language:** Swift 6
- **Framework:** SwiftUI (no UIKit except `UIApplication`/`UIImpactFeedbackGenerator` helpers)
- **Persistence:** UserDefaults (bookmarks only)
- **Data:** Static JSON (`facts.json`) — no networking

## Architecture

```
intermezzo/                    # Main app target
├── intermezzoApp.swift        # @main entry point + RootTabView
├── models/
│   ├── BookmarkManager.swift  # Bookmark persistence (UserDefaults, @Observable)
│   └── FactRotationService.swift # Timed rotation: daily offset + session offset
├── views/
│   ├── HomeView.swift         # Discover tab — hero, genre, recent, feed
│   ├── SavedView.swift        # Saved tab — bookmarks with search
│   ├── AllFactsView.swift     # Full fact list with search
│   ├── SplashScreenView.swift # Animated splash (16 @State vars, 242 lines)
│   ├── SplashDisplayView.swift # Replayable splash loop (new file)
│   └── Components/
│       ├── Card.swift         # Standard fact card with bookmark button
│       ├── CardHeroComponent.swift  # Large hero card with gradient bg
│       ├── CardRecentComponent.swift # Medium card with cat image
│       ├── CardSourcesComponent.swift # Source list + SourcesSheetView
│       └── GenreComponent.swift # Horizontal scrolling category chips
├── Theme/
│   └── DSColors.swift         # Design system: adaptive colors, WCAG AA
└── viewmodels/
    └── facts.json             # 1025-line JSON, version 5, 10 categories

intermezzoWidget/              # Widget extension target
├── FactModel.swift            # ⚠️ CENTRAL MODEL — Fact, FactLoader, Category,
│                              #    FactSource, FactData, Color(hex:) ALL here
├── facts.json                 # ⚠️ Symlink to ../intermezzo/viewmodels/facts.json
├── intermezzoWidget.swift     # Timeline provider + widget views (S/M/L)
├── intermezzoWidgetBundle.swift
├── AppIntent.swift
├── intermezzoWidgetControl.swift
└── intermezzoWidgetLiveActivity.swift
```

## Key Constraints

- **DO NOT** introduce UIKit dependencies — keep SwiftUI-native.
- **DO NOT** change the `facts.json` schema without updating `FactData` decoding.
- **DO NOT** remove `.shared` singletons without providing migration path — every view references them.
- **DO NOT** modify splash screen animation timing without testing on device — simulator timing differs.
- **Design system only through DSColors** — no hardcoded hex values in views.

## Build & Run

```bash
# Open in Xcode
open intermezzo.xcodeproj

# Select scheme: "intermezzo" (main app) or "intermezzoWidgetExtension" (widget)
# Target: iOS 18.0+
# Simulator: iPhone 16 Pro recommended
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

### Rotation Logic (HomeView)
- `dailyOffset`: based on day of year — same starting point for all users on a given day
- `sessionOffset`: increments every 30s via Timer
- `effectiveOffset = (dailyOffset + sessionOffset) % factCount`
- Changing genre resets session offset
- Pull-to-refresh advances by 3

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

### ⚠️ No Tests
Zero test targets. Zero test files. No CI. Every change is a manual verification burden.
First tests to add: `FactLoader` JSON parsing, `FactRotationService` offset math,
`BookmarkManager` persistence roundtrip.

### ⚠️ Singleton-Heavy Architecture
`FactLoader.shared`, `FactRotationService.shared`, and `BookmarkManager.shared` are the only
access points for core services. This makes unit testing impossible without modifying
singletons. `FactRotationService` uses an internal `Timer` — can't test without waiting
real 30-second intervals. Consider constructor injection or `@Environment` when adding tests.

## Verification Gates

Before claiming a change is done, run through these:

1. **Builds without errors** — `Cmd+B` in Xcode, both targets
2. **Home tab** — hero card rotates, genre chips filter, pull-to-refresh works
3. **Saved tab** — bookmark/unbookmark persists across app restarts
4. **All Facts** — search filters correctly, empty state shows
5. **Widget** — appears on Home Screen, shows facts, rotates
6. **Splash** — animates fully without visual glitches
7. **Dark mode** — all text visible, all surfaces distinct
8. **No console errors** — check Xcode console for JSON decode failures, bundle misses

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

All colors are adaptive (light/dark). WCAG AA compliant.

## Git Hygiene

```bash
# Before committing:
git status                    # No unexpected files
# Ensure .deepseek/ is in .gitignore (check before each session)
```

## Content Pipeline (Automated Facts)

Facts are auto-generated weekly via GitHub Actions — no manual editing needed.

```
GitHub Actions (cron: Monday 00:00 UTC)
  └── scripts/generate_facts.py
        ├── DeepSeek API (deepseek-chat): generate 10 facts
        ├── URL verification: HEAD request per source
        └── Append to facts.json, increment version
              │
              ▼
  git-auto-commit-action → push to main
              │
              ▼
  GitHub Raw CDN: raw.githubusercontent.com/.../facts.json
              │
              ▼
  iOS App (on launch)
    FactLoader.fetchRemoteIfNewer()
      ├── Compare remote version vs cache
      ├── Download → save to Documents/ + App Group container
      └── Reload facts
              │
              ▼
  Widget reads from App Group container (or bundle fallback)
```

**Remote URL:** `https://raw.githubusercontent.com/radityaaydin/intermezzo/main/intermezzo/viewmodels/facts.json`

**Local test:** `./scripts/test_generate.sh` (requires `DEEPSEEK_API_KEY`)

**Secrets needed:** `DEEPSEEK_API_KEY` in GitHub Secrets

**App Group:** `group.app.intermezzo` (must be enabled in both targets' capabilities)

## Related Resources

- Design system: `intermezzo/Theme/DSColors.swift` (fully documented with contrast ratios)
- Data schema: `intermezzo/viewmodels/facts.json` (version 5, 10 categories, rotating deliveries)
- Widget configuration: `intermezzoWidget/intermezzoWidget.swift` (TimelineProvider, 30-min rotation)
- Content pipeline: `scripts/generate_facts.py` + `.github/workflows/facts.yml`