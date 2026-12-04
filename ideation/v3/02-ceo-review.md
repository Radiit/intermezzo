# Intermezzo v3: CEO Review

Reviews [01-design-doc.md](01-design-doc.md). Mode: **SELECTIVE EXPANSION**. Hold the core idea, expand only where it fixes a risk.

## Premise check
The real problem is right: the open library lets people spend all the surprise on day one. Scarcity is a sound fix. But the plan as written punishes the two groups Intermezzo most needs: widget-first users and people who miss days. A streak that only ever takes things away is how streak apps lose people. Duolingo had to add Streak Freeze (it raised daily learners 0.38%) because pure loss drove people off.

## Inversion: how does v3 fail?
| Failure | Guard |
|---|---|
| Widget users see an empty app | Tapping the widget collects that day's fact. Opening the app from the widget is already the deep link, so this costs one line |
| Update wipes the library for existing users | Grandfather: anyone who had the app before v3 keeps every fact released up to the update day as collected. Clean, honest, no 1-star "you took my facts" reviews |
| A missed day feels like punishment | Missed facts aren't lost: the daily cycle brings undated facts back, and dated ones can be caught up by answering their question in Past facts (one catch-up per day). Scarcity stays, cruelty goes |
| New users open to empty screens | Day-one state: today's fact, a 1-fact Explore with the other categories shown as locked, and one line explaining "Every day adds a fact to your collection" |
| Phone change loses the score | Sync the collected set via iCloud key-value store (needs one entitlement, small data: a set of IDs) |

## Scope decisions (autonomous, see ledger)
| Item | Decision |
|---|---|
| Collected set + collect on Today/answer/bookmark | IN |
| Collect on widget tap | IN (fixes A2) |
| Explore/Search/Past filtered, locked teasers ("3 of 14") | IN |
| Collected count beside the quiz count | IN |
| Grandfather existing users | IN (fixes A4) |
| One catch-up per day in Past facts | IN (softens A5) |
| iCloud sync of the collection | IN, but separable: can ship in v3.1 if the entitlement slows review |
| Category-complete badges, share "I've collected N" | DEFERRED (v3.1) |
| Leaderboards, points | OUT |

## Verdict
**Build it, with the four guards.** Without the widget-tap collect and the grandfathering, don't ship it: it would hurt the users who already like the app. The one thing we still can't do is measure it (A8), so the success check is Gustavo's own week of use plus reviews.
