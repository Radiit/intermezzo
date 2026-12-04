# Intermezzo v3: Assumption Ledger (collections)

Every answer below was given in autonomous mode. Gustavo's own words: "flush all the user fact so fact is treated like streak score" and "person only got facts they collected". Everything else is research or inference, marked as such.

| # | Assumption | Where it came from | What breaks if wrong | Confidence |
|---|---|---|---|---|
| A1 | A fact counts as collected when the person sees it in the app on its day (Today screen shown) | Inference from "facts they collected" | Spec §Collect rule; the whole count | medium |
| A2 | Widget-only days do **not** count unless we add a "tap the widget" collect | Inference: a widget timeline is built ahead of time (intermezzoWidget.swift `makeTimeline`), so the app can't know a fact was actually on screen | Widget-first users (the stated core of the product) see an empty library. Kills retention for exactly the people v2 was built for | **low** |
| A3 | Answering the day's question, or bookmarking a fact, also collects it | Inference | Migration and the collect rule | high |
| A4 | Existing users keep what they already touched: bookmarks and quiz answers become collected; nothing else | Inference; there's no record of which days someone opened the app before this ships | Existing users open v1.2 and lose most of the library with no warning; possible 1-star reviews | medium |
| A5 | Missed days stay locked forever (no catch-up) | Inference from "treated like streak score": scarcity is the point | If wrong, the count means little; if right, it can feel punishing | **low** |
| A6 | Collection lives on device only (App Group defaults), lost on reinstall or new phone | Repo: no iCloud entitlement; entitlements hold only the App Group | People who change phones lose their score; that's the one thing a score can't do | medium |
| A7 | Duolingo-style streak effects carry over to a 1-fact-a-day app | Research: Duolingo reports day-7 retention up 1.7% from a streak animation, and 7-day streakers 3.6x likelier to finish (blog.duolingo.com/how-duolingo-streak-builds-habit). Wordle's one-a-day scarcity (news.northeastern.edu, Jan 2022) | Duolingo's streak sits on a course with a goal; Intermezzo has no end state, so the pull may be weaker | **low** |
| A8 | We can't measure whether it worked | Repo: no analytics | No way to tell a win from a loss after shipping; decision stays a guess | high |
| A9 | Undated facts still reach people through the daily cycle, so everything is collectable eventually | Repo: DailyPick cycles over the released pool | If the cycle changes, some facts become uncollectable | high |
| A10 | v2's own rule "Streaks, points, leaderboards OUT; one quiet answered-N-days count" is overruled by this idea | ideation/v2/02-ceo-review.md vs Gustavo's new message | If Gustavo still holds the v2 rule, the scope here is wrong | medium |
| A11 | The existing "played / right" quiz count on Today is the place the collected count joins, not a new screen | Repo: TodayView passes `played: quizState.answeredDays` | Spec §UI | high |
| A12 | Locked facts show as teasers ("3 of 14 in Space"), not hidden | Inference (CEO review choice) | Spec §Explore; empty-state work | medium |
