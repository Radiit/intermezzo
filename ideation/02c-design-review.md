# Intermezzo: Design Plan Review

Stage 2c (gstack `plan-design-review`, condensed). Based on the App Store screenshots in `marketing/raw/iphone/` (Today, widget, detail, Explore) and the code. Scope: approach B + share card + archive.

## Ratings (0–10) and what makes each a 10

| Dimension | Now | What a 10 looks like |
|---|---|---|
| Visual identity | **9** | Already distinctive: the dither texture, serif fact text and glasses mark do not read as a template. Keep it. Only risk: the share card must carry the same look. |
| Information hierarchy (Today) | **8** | The hero leads with a bold hook ("The first computer 'bug' was literal.") and the body follows. A 10 would make the hero's trust signal visible too: "2 sources ›" is there, but not whether they were checked. |
| Widget | **8** | The large widget shows the whole fact with source chips; the medium one pages with ↓. A 10 adds Lock Screen sizes, and gives the widget the same hook/body split as the hero (it currently runs the hook into the body). |
| Trust and honesty UI | **4** | The weakest area, and it is the wedge. Today it is one small grey footnote at the bottom of the detail page, and it says "reviewed by a person", which is false. Sources show "n.d." (no date), which looks unfinished. A 10 is laid out below. |
| Coherence of "today" | **5** | Today says "Friday, November 27", but opening the same fact shows "March 23, 2026" in the detail header. A user reads that as "this is old" or "this is broken". The release-by-local-day fix in the eng review removes this. |
| Empty and error states | **6** | "No Facts Yet" exists. Missing: notification permission denied, share-card render failure, offline first launch with a corrupt cache. |
| Return reasons | **3** | Nothing invites a second visit except the widget. The notification, the archive and the review prompt fill this in. |
| Accessibility | **7** | Labels exist on badges and rows, and system fonts scale. Needs a check of Dynamic Type at the largest sizes on the hero and widget, and a VoiceOver read of the share card button. |

## The trust layer (the most important design work in v1.0)

On the fact detail page, under the fact text, before "Sources":

```
┌────────────────────────────────────────────┐
│  WHAT THE SOURCE SAYS                      │
│  "…found an actual moth trapped in a relay │
│   and taped it into the logbook…"          │
│   — americanhistory.si.edu ↗               │
│                                            │
│  ✓ Checked against this page on 28 Nov 2026│
└────────────────────────────────────────────┘
Sources
 [Smithsonian National Museum of …   ↗]
 [Atlas Obscura                      ↗]

AI-drafted and checked automatically. It can
still be wrong — tap a source to see for yourself.
[ Report a mistake ]
```

Rules:
- The quote block appears only when `sourceQuote` exists. Older facts without one simply don't show it, with no "missing" state.
- The "Checked … on <date>" line uses `checkedAt`. When `sourceVerified == false`, it says "We couldn't confirm this against the source" in `DSColors.Status.warning` (this replaces the current ⚠ footnote).
- Drop "n.d." from source rows when there is no publication year.
- "Report a mistake" is a plain text button, not a big red button. It is a door, not an alarm.
- The honesty line replaces "Drafted with AI assistance and reviewed by a person".

On the Today hero: add a small "✓ checked" next to "2 sources ›" when `sourceVerified == true`. Nothing more; the hero stays clean.

## New surfaces

**Share card** (1080×1350):
```
┌──────────────────────────┐
│ ▓▓ dither, category tint │
│ TECHNOLOGY & COMPUTING   │
│                          │
│ The first computer "bug" │
│ was literal.             │   ← hook, large serif
│                          │
│ On September 9, 1947 …   │   ← body, clamps to fit
│                          │
│ Source: americanhistory  │
│ .si.edu                  │
│ ◎◎ Intermezzo            │
└──────────────────────────┘
```
Entry point: the existing Share button opens a sheet offering the image (default) or text. Long facts shrink the body text before clamping; they never get cut mid-sentence without "…".

**Past facts**: a "Past facts ›" row at the bottom of Today. It leads to a list grouped by month ("November 2026"), with `FactRow` rows showing the day ("Thu 26"). Empty state: "Past facts appear here, one a day."

**Notifications** (About sheet → new "Daily fact" section):
- Toggle "Daily fact", plus a time picker shown when it is on (default 08:00).
- Ask for permission only when the toggle is turned on, never at launch.
- If denied: the toggle turns off, with the line "Notifications are off for Intermezzo. Turn them on in Settings." and a link.
- Notification copy: title = category, body = the hook.

**Lock Screen widget**: rectangular shows the category in small caps and the hook in 2–3 lines; inline shows the hook. No dither, since the Lock Screen renders monochrome.

**Review prompt**: system sheet only, after the third save, once per version. No custom "Do you like Intermezzo?" pre-prompt.

## Copy changes

| Where | Now | Change to |
|---|---|---|
| Detail footer | "Drafted with AI assistance and reviewed by a person. Check the sources above." | "AI-drafted and checked automatically. It can still be wrong — tap a source to see for yourself." |
| About | "…reviewed by a person before they're published…" | "Facts are drafted with AI, then checked automatically against the source they cite. The checker can miss things, so every fact links its sources. Spotted a mistake? Report it and we'll fix or remove it." |
| Store description | "…reviewed by a person before they are published." | "Facts are drafted with AI and automatically checked against their sources. Every fact shows the line from the source that backs it up." |
| Privacy page | same claim | same wording as About |
| Review notes | same claim + "DeepSeek" | "drafted with an AI model on GitHub Models and checked automatically; no human review" |

## Not in scope (design)

- Redesigning Explore, Saved or Search; they work.
- Onboarding screens. The first launch shows Today directly, and adding the widget is explained in About and on the support page.
- An app-icon or splash rework.
