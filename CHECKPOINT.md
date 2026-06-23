# CHECKPOINT.md — Intermezzo Harness Session

> **Date:** 23 Juni 2026
> **Session:** Initial harness engineering — audit, fix, automate
> **Branch:** `feat/auto-facts` (local only — not yet pushed)
> **Status:** All code complete. 3 manual steps remaining.
> **Secrets:** `DEEPSEEK_API_KEY` set in GitHub repo (confirmed)

---

## What We Did

Raditya applied **harness engineering** to Intermezzo — from audit to automation.

### 1. Audit (Score: 14.5/60 → improved)

6 dimensions scored. 3 parallel sub-agents spawned:

| Agent | Task | Finding |
|-------|------|---------|
| Beluga | `facts.json` duplication | False alarm — it's a symlink |
| Narwhal | `Color(hex:)` duplication | Bug found: fallback `(1,1,1,0)` = invisible |
| Orca | `SplashScreenView` state | 16 @State vars → AnimationPhase enum proposed |

### 2. Fixes Applied

- **Absolute paths** removed from `FactLoader.init` (was machine-dependent)
- **Color(hex:) fallback** fixed: `(1,1,1,0)` → `(255,0,0,0)` — opaque black
- **`.deepseek/`** added to `.gitignore`

### 3. Harness File Created

`CLAUDE.md` — 214 lines at repo root:
- Project overview + architecture tree
- 5 key constraints (DO NOT rules)
- Build & run instructions
- Code patterns (data flow, Observable, bookmark, rotation)
- 7 Watch Out For warnings with file/line references
- 8 verification gates
- Design system quick reference
- Content pipeline architecture diagram

### 4. Automated Content Pipeline

| File | Purpose |
|------|---------|
| `scripts/generate_facts.py` | DeepSeek-V4-Flash → 10 facts/week + URL verification |
| `.github/workflows/facts.yml` | Cron: Monday 00:00 UTC + push on `feat/auto-facts` + manual dispatch |
| `scripts/requirements.txt` | `openai>=1.0.0` |
| `scripts/test_generate.sh` | Local test runner with auto-backup |

**Cost:** ~$0.002/run. **Per month:** ~$0.01.

### 5. Remote Content Delivery

**FactLoader** (`intermezzoWidget/FactModel.swift`):

```
Load chain (sync init):
  App Group container → Documents cache → class bundle → main bundle

Remote fetch (async, on launch):
  GitHub Raw → version compare → save to cache + App Group → reload
```

- `facts` and `categories` changed from `let` to `public private(set) var` for reload support
- `fetchRemoteIfNewer()` added — async, version-aware, saves to both cache and App Group

**App trigger** (`intermezzo/intermezzoApp.swift`):
- `Task { await FactLoader.shared.fetchRemoteIfNewer() }` on `.onAppear`

**Widget** — no code change needed:
- Widget's `FactLoader.shared` init checks App Group container first
- Main app saves to App Group → widget reads same file
- Fallback: bundled `facts.json` (always present)

---

## Files Changed (All Unpushed on `feat/auto-facts`)

```
Modified:
  .gitignore                          (+.deepseek/ entry)
  intermezzo/intermezzoApp.swift      (+fetch trigger on .onAppear)
  intermezzoWidget/FactModel.swift    (load chain, async fetch, bug fixes)

New:
  CLAUDE.md                           (harness file, 214 lines)
  CHECKPOINT.md                       (this file)
  scripts/generate_facts.py           (LLM generator, 252 lines)
  scripts/requirements.txt            (openai>=1.0.0)
  scripts/test_generate.sh            (local test runner)
  .github/workflows/facts.yml         (cron + push + dispatch)
```

---

## 🔴 Manual Steps (User Must Execute)

### Step 1: Push branch

```bash
cd /Users/radityaaydin/repos/intermezzo
git checkout -b feat/auto-facts
git add -A
git commit -m "feat: automated facts pipeline + remote content delivery"
git push -u origin feat/auto-facts
```

Push triggers workflow automatically (workflow has `push: branches: [feat/auto-facts]`).

### Step 2: Verify workflow

1. Go to `github.com/radityaaydin/intermezzo/actions`
2. Click "Generate Weekly Facts" workflow run
3. Wait ~2 minutes for completion
4. Verify: new commit from `intermezzo-bot` appears on `feat/auto-facts`
5. Verify: `facts.json` version incremented (5 → 6)
6. Spot-check 2-3 generated facts — are source URLs valid?

### Step 3: Enable App Group in Xcode

1. Open `intermezzo.xcodeproj`
2. Target "intermezzo" → Signing & Capabilities → "+" → App Groups
3. Add: `group.app.intermezzo`
4. Repeat for target "intermezzoWidgetExtension"
5. `Cmd+B` → build both targets
6. `Cmd+R` → run on simulator → check console for `FactLoader:` logs

### Step 4: Make test script executable + merge

```bash
chmod +x scripts/test_generate.sh

# After workflow verified:
git checkout main
git merge feat/auto-facts
git push origin main
```

---

## Architecture (Final State)

```
┌─────────────────────────────────────────────────────────┐
│                CONTENT PIPELINE                          │
│                                                          │
│  GitHub Actions (weekly Monday 00:00 UTC)                │
│    └── DeepSeek API → 10 facts → verify URLs → append    │
│              │                                           │
│              ▼                                           │
│  git-auto-commit → push facts.json to repo               │
│              │                                           │
│              ▼                                           │
│  GitHub Raw CDN (raw.githubusercontent.com/...)           │
│              │                                           │
│              ▼                                           │
│  iOS App (on launch)                                     │
│    ├── fetchRemoteIfNewer() → version check              │
│    ├── Save to Documents/ + App Group container          │
│    └── Reload facts                                      │
│              │                                           │
│              ▼                                           │
│  Widget reads from App Group container                   │
│    └── Fallback: bundled facts.json                      │
└─────────────────────────────────────────────────────────┘

Remote URL:
  https://raw.githubusercontent.com/radityaaydin/intermezzo/main/intermezzo/viewmodels/facts.json

App Group:
  group.app.intermezzo (both targets)
```

---

## Pending (Next Sessions)

| Priority | Task | Effort |
|----------|------|--------|
| 🟠 | SplashScreenView → AnimationPhase enum refactor | Medium |
| 🟠 | Widget views → use DSColors.Accent.primary | Small |
| 🟡 | First test target (FactLoader + FactRotationService) | Medium |
| 🟡 | README.md for humans | Small |
| 🟢 | Dependency injection (.shared → @Environment) | Large |

---

## Concepts Learned This Session

| Concept | Source |
|---------|--------|
| **Vibe coding** — passive, no verification, accept everything | Karpathy (Feb 2025) |
| **Test harness** — control framework for testing | Wikipedia |
| **Harness engineering** — "shaping the environment around AI agents" | walkinglabs/awesome-harness-engineering |
| **ACI** (Agent-Computer Interfaces) — tool design as engineering discipline | Anthropic |
| **Poka-yoke** — design tools so agents can't make mistakes | Anthropic |
| **Sub-agent parallel delegation** — spawn N agents, synthesize results | CodeWhale |
| **"Leave cleaner than you found it"** | CodeWhale Constitution |

## Session Stats

- **External sources verified:** 6 (Wikipedia ×2, Anthropic ×3, awesome-harness-engineering)
- **Sub-agents spawned:** 3 (Beluga, Narwhal, Orca)
- **Files created:** 7
- **Files modified:** 3
- **Bug fixes:** 2 (absolute paths, Color hex fallback)
- **Architecture decisions:** 5 (load chain, remote fetch, App Group, cron schedule, model choice)
