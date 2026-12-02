# Intermezzo v2: Design Review

## The loop, in two seconds
```
Home Screen (medium widget)                 after a tap
┌─────────────────────────────────┐        ┌─────────────────────────────────┐
│ SPACE & PHYSICS            Dec 1│        │ ✓ Right: Three                  │
│ How many hearts does an         │        │ Two pump blood to the gills,    │
│ octopus have?                   │   →    │ one to the rest of the body.    │
│ ( One )  ( Two )  ( Three )     │        │ Read why ›          ◎◎ 12 days  │
└─────────────────────────────────┘        └─────────────────────────────────┘
```
- Choices are pills, max 24 characters, in one row when they fit, stacked otherwise.
- Result copy is kind: "Right" / "Not quite: the answer is Three". No red X, no score.
- "N days" is the quiet count of days answered (not a streak; missing a day resets nothing).

## Surfaces
| Surface | Unanswered | Answered |
|---|---|---|
| Medium / large widget | question + 3 pill buttons | result, correct option, one-line hook, "Read why ›" |
| Small widget | question only; tap opens the app | result + correct option |
| Lock Screen rectangular | question (3 lines) | "✓ Three" or "Answer: Three" + hook |
| Notification | title "Today's question", body = question, long-press shows 3 answers | (system) |
| App Today | QuizCard on the dither hero | RevealCard → full fact, quote, sources |

## Trust rules for the quiz
- Never show a false statement anywhere. Options are short nouns/numbers/names, never sentences.
- The reveal links to the source. The app shows the verbatim quote under the fact, as today.
- When a fact has no checked quiz, show it as today: no fake question.

## Writing rules for generated questions
- Ask about the surprising part ("How many hearts…?", "What was the first computer bug?"), not trivia minutiae (years, decimals) unless the number IS the surprise.
- Options of the same type and length; no "All of the above"; no trick wording.

## Ratings (target after v2)
| Dimension | v1 | v2 target |
|---|---|---|
| Reason to act | 2 | 8 (answer in 2 s) |
| Glanceability | 4 (500-char text) | 8 (one question, 3 pills) |
| Trust | 8 | 8 (unchanged, extended to answers) |
| Calm | 8 | 8 (no streak pressure) |
