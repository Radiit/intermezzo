# Intermezzo v2: Engineering Review

Reviews the v2 scope. Builds on v1 architecture (`DailyPick`, App Group `WidgetState`, AppIntent widget buttons, local notifications).

## Data
New optional field on `Fact` (additive, `schemaVersion` stays 1, old builds ignore it):
```json
"quiz": { "question": "How many hearts does an octopus have?", "choices": ["One", "Two", "Three"], "answer": 2 }
```
Rules (validator + Swift decoding tolerance):
- `question` 10-110 chars, ends with "?"; `choices` exactly 3, each 1-24 chars, unique case-insensitively; `answer` 0-2.
- Choices are options, never sentences (no "." inside a choice).
Swift: `public nonisolated struct Quiz: Codable, Hashable, Sendable { question, choices, answer }`, `Fact.quiz: Quiz? = nil`, add `quiz` to `CodingKeys`. Every `Fact(...)` init site keeps compiling because of the default.
A decoded quiz that breaks the rules is treated as nil (`Fact.validQuiz`), so a bad file degrades to statement mode instead of a broken widget.

## Pipeline
- Generator: the draft prompt also returns `quiz`, and asks for 1-2 sentence facts ≤ 280 chars, hook first.
- New `quiz_check()` after `fact_check()`: the model gets the fact, the verbatim quote and the quiz, and must confirm the marked answer is supported and the other two are not. Code check too: the correct choice's normalized tokens (and any number in it) must appear in the fact text or the quote. Failure means the fact is kept **without** a quiz (statement mode), not rejected.
- New mode `quiz` (`scripts/quiz_facts.py`): adds quizzes to existing facts that have none, verified facts first, 40 per run, same fatal-error rules. Schedule 02:00 UTC daily; it does nothing once every fact has a quiz or a recorded failure (`quizChecked` date).
- Budget: one generation + one check call per fact. Worker cap is 120/day; the fact backfill finishes at 150 in about 2 days, after which the cap is free for quizzes (A5).

## Answer state (shared, A9)
`QuizLog` in `intermezzoWidget/` (both targets), stored as JSON in App Group defaults key `quiz.answers`:
```swift
struct QuizAnswer: Codable, Sendable { let day: String; let factID: String; let choice: Int; let correct: Bool; let at: Date }
```
- `record(day:factID:choice:correct:)`: first answer of the day wins; later taps are ignored (no retries).
- `answer(for day:)`, `answeredDays` (count), keep the last 120 days.
- Pure core (`QuizLog.Core`) operates on a value, so it is unit-tested without UserDefaults.

## Widget
- `AnswerQuizIntent(factID, day, choice)` in `WidgetIntents.swift`: verifies `factID` is today's fact for `day`, records, returns; WidgetKit reloads.
- `makeTimeline` adds `answer: QuizAnswer?` to `FactEntry`.
- Medium/large: unanswered → question + 3 buttons; answered → result + correct option + fact hook + deep link. Small: question, tap opens app. Lock Screen rectangular: question; inline: "Today: <question>".
- Fact without a valid quiz → today's statement layout, unchanged (A8).

## Notification (A10)
- Body becomes the question; title "Today's question" (category name as subtitle).
- One `UNNotificationCategory` per scheduled day (`quiz-YYYY-MM-DD`) with 3 non-foreground actions titled with the choices; `setNotificationCategories` with the 7 categories on every reschedule.
- `NotificationDelegate.didReceive`: action `choice-N` → `QuizLog.record` + `WidgetState.reloadWidgets()`; default tap → open the app on today's question/reveal.
- Facts without a quiz keep today's notification (hook as body).

## App
- Today hero: `QuizCard` when unanswered, `RevealCard` after (result, correct option, hook, "Read the fact ›" into `FactDetailView`). Detail shows "Your answer: …" for today's fact.
- Reload `QuizLog` on `scenePhase == .active` (answers may come from widget or notification).

## Error / rescue map
| Path | Failure | Handling | User sees |
|---|---|---|---|
| Decode | quiz missing or invalid | `validQuiz == nil` | statement mode |
| Intent | stale widget (yesterday's fact) tapped after midnight | intent checks fact is today's; ignores otherwise; reloads | fresh question |
| Intent | double tap | first answer wins | result |
| Notification action | app not launched yet | delegate set in `init()`, records in background | widget shows result on next reload |
| Pipeline | quiz check fails | fact kept, no quiz | statement mode for that day |
| Pipeline | 0 quizzes added | mode exits 1 (red run) unless nothing was due | GitHub email |

## Tests
Swift: `Quiz` validation (6), `QuizLog.Core` (first answer wins, per-day, pruning, counts: 5), intent guard logic as a pure function (3), notification plan with categories/body (3), decoding with/without quiz (2).
Python: validator quiz rules (5), `quiz_check` code check (numbers, tokens: 4), quiz mode selection/limits (3), prompt/length rule (1).

## Rollback
Additive field; old builds ignore it. App falls back to statement mode when `quiz` is absent, so removing quizzes from the data is a safe rollback.
