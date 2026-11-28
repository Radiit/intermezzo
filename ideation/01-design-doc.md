# Intermezzo: Office Hours Design Doc

Stage 1 of the ideation chain. Mode: **startup** (the goal is an App Store product people choose to install).
Written 2026-11-28 in autonomous mode. Every answer the user did not give is logged in [ASSUMPTIONS.md](ASSUMPTIONS.md).

## The idea as stated

An iOS app that puts one short, sourced fact on the Home Screen every day, through a widget, with an app for browsing, searching and saving. Facts are AI-drafted weekly by a GitHub Actions pipeline, checked automatically against their cited source page, and released one per day.

Decisions the user already made in this session:
- Ship free for v1.0. Revisit the business model later.
- No human review of facts. The product must say honestly that facts are AI-drafted and can be wrong or misleading.
- Success means people find it useful, or at least fun ("seru").

## The six forcing questions (answered as a skeptic)

### 1. Demand reality: who wants this badly enough to install it?

Nobody is desperate. This is a "nice small pleasure" product, not a painkiller. The demand that exists is real but shallow. The App Store has many fact-of-the-day apps with widgets ([Fact of the Day](https://apps.apple.com/us/app/id1593916144), [Factastic](https://apps.apple.com/app/id6455684536), [Fun Facts: Daily Trivia](https://apps.apple.com/app/id1567735316)), so people do install this category. None of the evidence I found shows anyone actively hunting for a better one.

**Honest answer:** demand is proven for the category, not for Intermezzo. Assumption A1.

### 2. Status quo: what do people do today instead?

- They install one of the many free fact apps, usually with ads or a subscription.
- They get "did you know" content from social feeds, Reddit's r/todayilearned, or Wikipedia's "Did you know".
- They do nothing, and that is the biggest competitor.

What they complain about, from review aggregators (directional, small sample):
- **Repeats.** One user of Daily Random Facts reports seeing the same fact again ([reviews](https://justuseapp.com/en/app/924977069/daily-random-facts/reviews)).
- **Inaccurate or misleading facts**, including one that contradicted its own linked article (same source).
- **False information, subscription charges and lack of credibility** ([Kimola report](https://kimola.com/reports/insightful-daily-random-facts-app-customer-feedback-report-app-store-us-148150)).
- **Sources too weak or too few** in an app that does cite them ([Daily Fun Facts reviews](https://justuseapp.com/en/app/1477824910/ultimate-facts-did-you-know/reviews)).

### 3. Desperate specificity: who exactly is the first user?

Not "curious adults". The narrowest real person:

> An iPhone owner who already uses Home Screen widgets, likes reading science and history trivia, and has been burned by a fact app that was wrong, full of ads or behind a paywall. They want one good thing a day, with the receipts, and nothing else.

This is a guess built from the complaint patterns above, not from talking to users. Assumption A2.

### 4. Narrowest wedge: what is the smallest thing that wins?

**"The fact app that shows its receipts and admits when it might be wrong."**

The wedge is not more facts or nicer design. It is trust. Concretely:
- Every fact quotes the exact sentence from the source that supports it (the pipeline already extracts this quote and then throws it away).
- Honest labels: "AI-drafted, checked against the source on <date>, can still be wrong."
- A one-tap "Report a mistake" link, and visible removal of bad facts.
- No ads, no account, no tracking.

The wedge only works if it is visibly true. One viral "this app is wrong" screenshot breaks it.

### 5. Observation: what have we actually seen?

Very little first-hand:
- The developer has a working app, widget and pipeline.
- The pipeline caught one misleading fact (`banana-dna`) and removed it, which proves the trust instinct.
- The pipeline has never produced a fact on its own schedule (it reached `main` only on 2026-11-27, and the DeepSeek account had no balance).
- No users, no TestFlight data, no reviews.

**Honest answer:** zero user observation. The first TestFlight cohort is the observation step. Assumption A3.

### 6. Future fit: does this get better or worse as the world changes?

- **Worse:** AI makes generic fact content free and infinite, so "facts" alone become worthless. Apple's on-device models may make daily-fact features a system commodity.
- **Better:** the same flood of AI content makes *verified, quoted, sourced* content more valuable. A small product that is strict about receipts gets more distinctive as the noise grows.

The strategy must lean into the second trend. If Intermezzo ever drops the receipts to grow volume, it becomes one of a hundred clones.

## Problem statement

Daily fact apps are a crowded category, and users complain that they repeat, are sometimes wrong, and give no way to check. Intermezzo's job is to be the one people trust: a small daily fact with its evidence quoted, its limits stated honestly, and nothing asked of the user in return.

## Constraints

- Solo developer, no budget for a paid AI API (the pipeline now uses GitHub Models' free tier).
- iOS 26.2 minimum (from `IPHONEOS_DEPLOYMENT_TARGET`). CLAUDE.md says iOS 18, which is out of date.
- SwiftUI only, no UIKit beyond the existing helpers.
- No backend. Content is a static `facts.json` on GitHub raw.
- No analytics SDK (the privacy promise). Success must be read from App Store Connect.

## Chosen approach

Approach B, "trust-first launch", chosen by the user in the CEO review. See [02-ceo-review.md](02-ceo-review.md).

## Open questions for the user

1. Can we keep the verbatim source quote that the pipeline already extracts and show it under each fact? (This is the strongest form of the wedge.)
2. Is a 150-fact floor at launch acceptable, given the free model's daily rate limit?
3. Who is the first TestFlight cohort: friends, an online community, or nobody before launch?
