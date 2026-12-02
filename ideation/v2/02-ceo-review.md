# Intermezzo v2: CEO Review

Reviews [01-office-hours.md](01-office-hours.md). Mode: **SCOPE REDUCTION** around one loop (A12: solo build; the problem is focus, not breadth).

## Premise check
v1 shipped trust: quotes, check dates, honest copy. It did not ship a reason to act. Evidence: the builder ignores both the notification and the widget. Adding more surfaces (Past facts, share card, tutorial) did not change that, and more of the same won't.

**The bet:** turn the fact of the day into the *question* of the day. Answer in two seconds where you already look. Get the sourced fact as the reward.

## Inversion: how does v2 fail?
| Failure | Why it would happen | Guard |
|---|---|---|
| Quiz plants misinformation | A false option or a wrongly marked answer sits on a Home Screen all day | 3 short options, never a false statement; correct answer must be supported by the stored quote (model + code check); facts without a checked quiz fall back to statement mode |
| Still ignored | The question is boring or too hard | Questions generated from the surprising part of the fact; 3 options, not open recall; measure with the dogfood week before anything else |
| Friction | Answering requires opening the app | Answer on the widget and from the notification itself |
| Gamification creep | Streaks, points, leaderboards pull focus | Not in v2. One quiet "answered N days" count |
| Budget | Quiz backfill competes with the fact backfill for the free Worker cap | Run quiz backfill after the pool hits 150 (about 2 days); 40 facts per run |

## Scope decisions (autonomous, see ledger)

| Item | Decision |
|---|---|
| Daily 3-option question in data and pipeline | IN |
| Answer on widget (medium, large), question on small + Lock Screen | IN |
| Answer from the notification (action buttons) | IN |
| App: question card on Today, reveal, then the full sourced fact | IN |
| Shorter facts going forward (1-2 sentences, ≤ 280 chars) | IN |
| "Answered N days" count | IN (quiet, no streak pressure) |
| Streaks, points, leaderboards | OUT |
| Share a question to friends | DEFERRED (v2.1) |
| More than one question a day | OUT |
| Rewriting existing long facts | OUT (only new facts are shorter) |

## What we stop doing
No new feature work outside this loop until the dogfood week (spec #6) says whether people answer.

## Success (A11)
Week 1: the builder answers on ≥ 5 of 7 days; 3 TestFlight friends answer on ≥ 4 of 7. Measured from the App Group answer log on each device (no analytics SDK) plus asking them.
