# TODOS

Source: CEO review + spec, 2026-11-28 (approach B "trust-first launch"). Full plan: `ideation/03-spec.md`.

## Decisions

- **Business model:** free for v1.0, no paid tier. Revisit after launch.
- **No human review of facts.** Say honestly that facts are AI-drafted, checked automatically, and can be wrong. Never "reviewed by a person".
- **Success:** people find it useful, or at least fun ("seru"). Read installs, ratings and retention from App Store Connect; no analytics SDK.
- **Mistake reports:** email radityaaydin@gmail.com with subject "false intermezzo".
- **First testers:** friends. A build is already in App Review.

## Blocking

- [x] **Pipeline model:** GitHub Models answered `200 "OK"` to every path and Gemini refused the key ("free tier not available for this project"). The pipeline now uses Workers AI through `cloudflare/llm-worker` (personal Cloudflare account, Workers Free plan): `FACTS_PROVIDER=cloudflare`, `FACTS_BASE_URL=https://intermezzo-llm.radityaaydin.workers.dev/v1`, `FACTS_API_KEY` = the Worker's shared secret. Free only: Workers AI's free allowance (10,000 neurons/day, errors instead of billing on the Free plan) plus a 120-calls/day cap in the Worker. **Check the first real run and the neuron use in the Cloudflare dashboard.**
- [ ] Backfill to 150 facts: **automatic** from 2026-11-28, daily 01:00 UTC (08:00 WITA), up to 20 facts per run, stops by itself at 150 (`--until-total`). Expect 4–5 days. Then check the category floor (min 12 each; Space & Physics was lowest at 5) and run mode `recheck` twice to verify the 46 older facts. After launch, delete the `0 1 * * *` cron line from `facts.yml` (it is a harmless no-op once the pool is full).

## Done (code in this repo, tests passing)

- [x] #0 Honest copy: About, detail footer, privacy, support, store description, review notes, pipeline comments.
- [x] #1 Pipeline code: `sourceQuote` + `checkedAt`, `--backfill`, `recheck_facts.py`, validator rules, modes, monthly recheck, auto-merge after validation, 26 Python tests. **Not yet exercised against a working model.**
- [x] #2 `DailyPick` (release by local calendar day, stable fallback, no repeats), `intermezzoTests` target (44 tests), `app-tests.yml`.
- [x] #4 Trust layer: quote block, check status, honesty footer, report-a-mistake link, "✓" on the hero chip, no "n.d.", "Today" label on today's fact.
- [x] #5 Opt-in daily notification (local, 7 days ahead, rescheduled on data change).
- [x] #6 Lock Screen widget (rectangular, inline).
- [x] #7 Share as image card (1080x1350) or text.
- [x] #8 Past facts archive.
- [x] #9 Review prompt after the third save, once per version.

## Before submitting the next build (#10)

- [ ] Put the real screen-recording link in `fastlane/metadata/review_information/notes.txt` (still `<PASTE RECORDING LINK HERE>`).
- [ ] On a physical iPhone: widget and app show the same fact, Lock Screen widget, notification permission and tap, share to Photos, dark mode, Dynamic Type XXXL.
- [ ] Check the first run of `app-tests.yml` on a macOS runner (written without one).
- [ ] The build currently in review still has the old "reviewed by a person" text. The fixes are in this repo; ship them in the next version and update the store description then. (Review notes fixed in the pre-1.1 PR.)
- [ ] Re-capture screenshots to show the trust layer (`marketing/raw/iphone/03-detail.png`).
- [ ] Delete the unused `DEEPSEEK_API_KEY` repo secret.
- [ ] Decide whether to keep or delete the local export zips and `ios 2/`, `ipad/` (now git-ignored, not deleted).
- [ ] Make sure pushing to `main` does not start an unwanted Xcode Cloud build (`intermezzo.xcodeproj/xcshareddata/xcodecloud/` is untracked).

## Next (v2: question of the day)

- [x] Spec reviewed and built (2026-12-03): quiz in data + pipeline (#1), shared answer log + widget intent (#2), widget asks/answers (#3), Today question card + reveal (#4), notification asks with long-press answers (#5). Pipeline parts are on `main`; app parts are committed locally, not pushed.
- [ ] Quiz backfill: running daily 03:00 UTC (25 facts/run, 2 tries each, up to 3 days per fact). First real run showed vague questions; fixed with a stricter prompt + standalone check (yield then 3/10, retries added). Watch the yield; target >= 80% of facts with a quiz.
- [ ] Not verified yet: the widget answer buttons and the notification long-press answers on a real device (#3, #5). The app flow was checked in the simulator.
- [ ] #6 Dogfood week: builder >= 5/7 days, 3 friends >= 4/7. If it fails, re-run office hours; do not add features.
- [x] Pre-1.1 review fixes (2026-12-03, PR `fix/pre-1.1-review`): today's fact pinned per day so mid-day backfill cannot swap it (and void an answer); notifications use the same pins; quiz backfill starts with the next 14 days' facts; Past facts starts at launch day; review notes, description, release notes and name match the app.
- [ ] Quiz coverage: 4 of 128 facts had a question on 2026-12-03. Check the next quiz runs reach the upcoming days first.
- [ ] Small copy follow-up: the "Add the widget" card still says "See today's fact"; it could say "Answer today's question".

## Deferred

- [ ] Widget topic picker (App Intent category setting). Revisit when saves show which categories people like.
- [ ] Indonesian localization of UI and facts (large: facts need translating and re-verifying).

## Revisit later

- [ ] **Business model.** Options once there is launch data: tip jar, one-time topic packs, small subscription. Keep "no account, no ads, no tracking".
- [ ] A real human spot-check, if the claim of review is ever wanted back.
- [ ] Clean up 3 old git stashes.
