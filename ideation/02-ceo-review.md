# Intermezzo: CEO Review

Stage 2. Reviews [01-design-doc.md](01-design-doc.md) (left unchanged).
Mode: **Selective Expansion**, chosen by the user in this session (the ideate default would be Scope Expansion; see A14).
Approach: **B, trust-first launch**, chosen by the user.

## System audit (2026-11-28)

| Finding | Evidence |
|---|---|
| 46 facts. `WidgetState.dailyIndex` is `(dayOfYear-1) % count`, so facts repeat every 46 days, and the index jumps whenever `count` changes. | `intermezzoWidget/WidgetState.swift:73` |
| The weekly pipeline has never produced a fact on schedule. | `facts.yml` reached `main` on 2026-11-27; the DeepSeek account returned 402 on every call (run 46078970763) |
| Pipeline switched to GitHub Models (free) in this session, uncommitted. | `scripts/generate_facts.py`, `.github/workflows/facts.yml` |
| Categories are uneven: life sciences 9, technology 2. | `facts.json` |
| All 46 facts have `sourceVerified: nil`. | `facts.json` |
| "Reviewed by a person" appears in 5 user-facing places and is now false. | `AboutView.swift:35`, `FactViews.swift:137`, `description.txt:7`, `notes.txt:20`, `docs/privacy.md:27` |
| No notifications, no review prompt, no Lock Screen widget. | grep; `supportedFamilies` is small/medium/large only |
| No tests, no CI for the app. | CLAUDE.md |
| Review notes still say `<PASTE RECORDING LINK HERE>`. | `fastlane/metadata/review_information/notes.txt` |
| About 44MB of zips and stray `ios 2/`, `ipad/` folders untracked in the repo. | `git status` |
| Deployment target is iOS 26.2, CLAUDE.md says iOS 18. | `project.pbxproj` |

## Premise check

The product is "one trusted fact a day", and the widget is the product. The risks, in order:
1. **Content runs out or repeats** (46 facts, dead pipeline).
2. **Trust claim is false** ("reviewed by a person").
3. **No reason to come back** after the novelty fades.

Design polish (dither shader, Blender splash) is already strong and is not the bottleneck.

## Dream state

```
CURRENT                         THIS PLAN (v1.0)                  12-MONTH IDEAL
46 facts, repeats on day 47 ->  150+ facts, live free pipeline -> Trusted, source-first
pipeline never ran              honest AI labels + quotes         daily-knowledge brand;
false "reviewed" claim          share card, archive,              topic picker, Indonesian,
widget only                     notification, Lock Screen         maybe paid packs
```

## Approaches considered

| | A: Ship-ready minimum | **B: Trust-first launch (chosen)** | C: Ideal architecture |
|---|---|---|---|
| Summary | Fix pipeline, backfill, verify sources, submit | A + visible verification, notification, Lock Screen widget, review prompt | B + packs, Watch, iCloud sync, testable data layer |
| Effort | S | M | L |
| Risk | Low | Medium (schema change) | High |
| Completeness | 5/10 | 8/10 | 10/10 |

## Scope decisions (made by the user)

| # | Proposal | Effort | Decision |
|---|---|---|---|
| 1 | Widget topic picker (App Intent) | S–M | DEFERRED |
| 2 | Share-as-image card | S | ACCEPTED |
| 3 | "Yesterday and earlier" past-facts archive | S | ACCEPTED |
| 4 | Indonesian localization | L | DEFERRED |

## Business decisions (made by the user)

- Free for v1.0; revisit monetization after launch.
- No human review. Be honest that facts can be wrong or misleading.
- Success = people find it useful or fun ("seru").

## Decisions taken in autonomous mode (review these)

| Decision | Why | Ledger |
|---|---|---|
| Keep the verbatim source quote the pipeline already extracts, store it in `facts.json`, show it under each fact. | It is the strongest proof of the trust wedge and costs almost nothing: `fact_check()` already returns it. | A5 |
| Auto-merge the weekly PR when validation passes. | Without human review, an unmerged PR means no new facts ever ship. | A11 |
| "Today's fact" = the fact released today; fallback = no-repeat cycle through older facts. | Fixes the repeat and index-jump bugs, and matches the drip-release design. | A8 |
| Add "Report a mistake" (mailto with fact id). | Needed to make the honesty copy credible without a backend. | A12 |
| Launch floor of 150 released facts. | About 5 months before any fallback repeat. | A7 |

## Failure modes (inversion: how does this fail?)

| Failure | Trigger | User sees | Mitigation in spec |
|---|---|---|---|
| A wrong fact goes viral | AI drafts a plausible falsehood; checker accepts a weak quote | Screenshot of Intermezzo being wrong | Quote shown, honest label, report link, fast removal via `removed` list |
| Pipeline silently stops again | Token, quota or model change | Same fact cycle, no new facts | Pipeline now exits red; GitHub emails owner; buffer check |
| Free tier limits shrink | GitHub changes Models quotas | Fewer facts per week | `FACTS_MODEL` env switch; 14-day buffer |
| Widget and app disagree on today's fact | Time zone change, index math | Confusion, "which is today?" | Single pure function for the daily pick, tested |
| Notification shows a fact later removed | Notification scheduled days ahead | A pulled fact appears | Reschedule notifications on every data update |
| App Review rejects | Missing recording link, false claims, AI disclosure | Launch delay | Spec launch checklist |

## Not in scope for v1.0

- Widget topic picker (deferred).
- Indonesian localization (deferred).
- Paid tier, tip jar (revisit after launch).
- Apple Watch, iCloud sync, curated packs.
- Analytics SDK (conflicts with the privacy promise).
- Rewriting singletons for dependency injection (tests target pure functions instead).
