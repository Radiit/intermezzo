# Epic: Question of the day (guess first)

Source: [01-office-hours.md](01-office-hours.md), [02-ceo-review.md](02-ceo-review.md), [02b-eng-review.md](02b-eng-review.md), [02c-design-review.md](02c-design-review.md). Assumptions: [ASSUMPTIONS.md](ASSUMPTIONS.md).
Verified against `main` at `2905af2` on 2026-12-01 (108 facts, version 12, 62 with a source quote).

## Context
The builder, our one real user, ignores the daily notification and has the widget installed but doesn't read it. He said a "guess first" moment would bring him back. The app currently asks nothing of the user: the widget only pages and saves (`WidgetIntents.swift`), the notification is a statement (`NotificationPlan.preview`), and facts run 400-550 characters.

**Change:** every fact gets a checked 3-option question. The widget, the notification and the Today screen ask it; answering reveals the sourced fact.

**Done means:** the question loop works on widget, notification and app, every quiz is source-checked, and the dogfood week (#6) reports the answer rate.

## Child issues
| # | Title | Priority | Effort (human / CC) | Depends on |
|---|---|---|---|---|
| 1 | Quiz in the data and pipeline (+ shorter facts, quiz backfill) | Critical | 1.5 d / 1.5 h | - |
| 2 | Shared answer state (`QuizLog`) and `AnswerQuizIntent` | Critical | 0.5 d / 30 m | 1 (model) |
| 3 | Widget: ask and answer on Home Screen and Lock Screen | Critical | 1 d / 1 h | 2 |
| 4 | App: question card and reveal on Today | High | 0.5 d / 45 m | 2 |
| 5 | Notification asks the question, answers from the notification | High | 0.5 d / 45 m | 2 |
| 6 | Dogfood week and on-device QA | Critical | 7 days elapsed | 3, 4, 5 |

```
#1 data+pipeline ──> #2 QuizLog+intent ──┬──> #3 widget ───┐
                                         ├──> #4 app ──────┼──> #6 dogfood week
                                         └──> #5 notification┘
```
Sequencing: the model (#1) is needed by everything; quiz backfill takes ~2-4 calendar days on the free Worker, so it starts first. #3 is the highest-value surface (where the user already looks), so it goes before #4 and #5.

---

## #1 Quiz in the data and pipeline
**Schema** (additive; `schemaVersion` stays 1):
```json
"quiz": { "question": "How many hearts does an octopus have?", "choices": ["One", "Two", "Three"], "answer": 2 },
"quizChecked": "2026-12-01"
```
`quizChecked` records an attempt (also set when no valid quiz could be made) so the quiz mode doesn't retry forever.

**Files**
| File | Change |
|---|---|
| `intermezzoWidget/FactModel.swift` | `Quiz` struct; `Fact.quiz: Quiz? = nil`; `CodingKeys` + `quiz`; `Fact.validQuiz` (rules below, else nil) |
| `scripts/generate_facts.py` | prompt returns `quiz`; facts 1-2 sentences ≤ 280 chars, hook first; `quiz_check()` (model + code); on failure keep the fact without quiz |
| `scripts/quiz_facts.py` (new) | mode `quiz`: facts without `quizChecked`, verified first, max 40 per run |
| `scripts/validate_facts.py` | quiz rules |
| `.github/workflows/facts.yml` | mode `quiz`; cron `0 2 * * *` daily (no-op when nothing is due) |
| `scripts/tests/` | tests below |

**Quiz rules** (validator and `validQuiz`): question 10-110 chars ending "?"; exactly 3 choices, each 1-24 chars, unique ignoring case, no "." inside; answer 0-2.
**Code check in `quiz_check`:** the correct choice's normalized words (numbers exactly) appear in the fact text or the quote; neither distractor appears there as the same phrase.

**Acceptance**
1. A `weekly` or `backfill` run adds facts whose `fact` ≤ 280 chars and that carry a valid `quiz` (or `quizChecked` with no quiz when the check failed).
2. A `quiz` run adds quizzes to at most 40 existing facts and sets `quizChecked` on each fact it tried; it never changes `fact`, `sources` or `sourceQuote`.
3. After the backfill finishes, ≥ 80% of facts have a valid quiz within 4 days.
4. Validator rejects: 2 choices, a 25-char choice, a sentence choice, duplicate choices, answer 3, question without "?".
5. Python tests pass (existing 44 + about 13 new).

## #2 Shared answer state and intent
**Files:** `intermezzoWidget/QuizLog.swift` (new, both targets), `intermezzoWidget/WidgetIntents.swift`.
- `QuizLog.Core` (pure, value type): `record(day:factID:choice:correct:at:)` first answer per day wins; `answer(for:)`; `answeredDays`; prunes > 120 days.
- `QuizLog` persists `Core` as JSON under App Group key `quiz.answers`.
- `AnswerQuizIntent(factID, day, choice)`: records only if `DailyPick.fact(for: day)` is that fact and `day` is today; otherwise no-op. Calls `WidgetState.reloadWidgets()`.

**Acceptance:** second answer the same day is ignored; an answer for yesterday's fact after midnight is ignored; `answeredDays` counts distinct days; data older than 120 days is pruned; 8+ Swift tests.

## #3 Widget
**Files:** `intermezzoWidget/intermezzoWidget.swift`.
- `FactEntry.answer: QuizAnswer?`; `makeTimeline` reads `QuizLog`.
- Medium/large unanswered: category, question, 3 pill `Button(intent: AnswerQuizIntent…)`. Answered: "Right" / "Not quite: the answer is X", hook (one line), "Read why ›" (deep link), "N days".
- Small: question (tap opens app) / result + correct option.
- Lock Screen rectangular: question / "✓ X" or "Answer: X" + hook. Inline: "Today: <question>" / "Answer: X".
- No valid quiz: today's layout unchanged.

**Acceptance:** on device, tapping a choice on the medium widget shows the result within 1 s without opening the app; the app's Today shows the same answer afterwards; every pill text fits at the largest supported Dynamic Type (capped at xxxLarge) without truncation for all current quizzes (checked by a test that measures the longest choice against the 24-char rule).

## #4 App
**Files:** `intermezzo/views/TodayView.swift`, new `intermezzo/views/Components/QuizCard.swift`, `FactViews.swift` ("Your answer" row for today's fact).
- Unanswered → `QuizCard` (dither hero, question, 3 buttons). Answered → `RevealCard` (result, correct option, hook, "Read the fact ›").
- Reload `QuizLog` on `scenePhase == .active`.
**Acceptance:** answering in the app shows the reveal and updates the widget; answering on the widget then opening the app shows the reveal, not the question.

## #5 Notification
**Files:** `intermezzo/models/DailyNotifications.swift`, `intermezzoApp.swift`.
- Plan gains `question` + `choices`; body = question, title "Today's question", subtitle = category.
- Register 7 categories `quiz-YYYY-MM-DD` with actions `choice-0..2` (titles = choices, not foreground).
- `NotificationDelegate`: action → `QuizLog.record` + widget reload; default tap → open Today.
- No quiz → current notification unchanged.
**Acceptance:** long-pressing the notification shows 3 answers; choosing one records it without opening the app, and the widget shows the result; 3+ Swift tests on the plan.

## #6 Dogfood week and QA
- Install via TestFlight on the builder's phone and 3 friends'. Each device keeps its own `QuizLog`; at day 7, read "N days" in the app.
- **Pass:** builder ≥ 5/7 days, friends ≥ 4/7 (A11). **Fail:** stop and re-run office hours with what they said; do not add features.
- Device QA: widget answer, Lock Screen, notification answer, midnight rollover, dark mode, Dynamic Type xxxLarge.

## Testing plan
| Layer | What | Count |
|---|---|---|
| Swift unit | `Quiz` rules, `QuizLog.Core`, intent guard, notification plan, decode with/without quiz | ~20 |
| Python unit | validator quiz rules, `quiz_check` code check, quiz mode selection, length rule | ~13 |
| Integration | `quiz` and `backfill` runs in Actions | 2 runs |
| Device | widget/notification/app answer paths, midnight, Dynamic Type | 6 checks |

## Rollback
Additive data; old builds ignore `quiz`. Removing quizzes from `facts.json` returns every surface to statement mode. App changes revert per issue.

## Out of scope
Streaks, points, leaderboards; share-a-question (v2.1); more than one question per day; rewriting existing long facts; accounts or analytics.

## Effort
Code ~3.5 human days / ~4-5 h with Claude Code. Quiz backfill 2-4 calendar days. Dogfood 7 days.
