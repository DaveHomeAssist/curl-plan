# CurlPlan

> Personal curling calendar, planner, game log, and ice notes.

## Task Queue

Active cross-agent work lives in [QUEUE.md](QUEUE.md) on `main`. Claim an `open` task via git commit+push (`queue: claim Q-XXX (<agent>)`) before starting work, and follow its "How to Claim" rules. Each task is also a row in `DB | Agent Work Queue` in Dave's Notion, the one task list for every agent: add, claim and close the row to match, with the date, the result and a commit or PR link.

## Engineering policy

**Dependencies, build steps, backends, servers, databases, auth, and external
services are all allowed — and encouraged wherever they make the product better.**
Reach for npm packages, a bundler, an API, real-time sync, hosted services — whatever
fits the job.

There is **no "single-file / no-build / no-dependency / local-first / no-backend"
rule** here. That was an inherited root-repo artifact; it is dead and must not be
reintroduced. The app is a single static file *today* — a starting point, not a
constraint. Grow it however the roadmap needs.

## Project Overview

Two coexisting apps in one repo:

- **Root (`index.html`) — Hi-Fi app.** The promoted "Passport + Locker Room"
  concept: a mobile-first single-file app (today). Screens: Passport (home),
  Locker Room (feed), Stop detail, Curler profile, Spiels, Roster. Tab + push/back
  navigation, follow/unfollow, Ice/Arena theming, deep links, offline shell.
- **Classic (`classic/`) — original planner.** Personal curling calendar, game
  logger, practice tracker, ice condition notes, and daily game planner. Six views,
  split CSS/JS assets, offline via its own service worker. Archived but still live.

## Stack

### Root Hi-Fi app
- A single-file HTML app (`index.html`) today, web fonts only — a build step, dependencies, and a backend are all fair game
- Appearance prefs persisted to localStorage under `curlplan-hifi-prefs-v1`
- Social/log state persisted to localStorage under `curlplan-hifi-state-v1:<userId|demo>`
  (one blob per session — `storeKey()`; a legacy global `curlplan-hifi-state-v1` blob is
  migrated into the demo bucket once at boot): follows, likes, spiel registrations, user
  posts, club visits, reviews, ice reads, message threads. Seed data is the baseline; the
  store holds the user's overrides + additions (`isFollowing`/`likeCount`/`spielStatus`/
  `allPosts` derive seed + store). Posts stamp `author:"me"` + `at:Date.now()`; the store
  is rehydrated (`refreshStore()`) on every auth change. Real accounts derive Passport
  telemetry live from their own store (`derivedStats()`); demo stats stay with the demo.
- Web auth is still demo-only: `curlplan-hifi-auth-v1` stores only a demo session
  and migrates away any legacy local password records. The web preview does not
  collect email or password.
- iOS accounts (decided 2026-12-05, Dave): local-first. The season always lives on
  the device; an optional account (handle + password, never email) backs it up and
  syncs it through `services/account-backend` (dev host `dominic` on the tailnet,
  `CurlPlanAccountBackendURL` in Info.plist; `CURLPLAN_ACCOUNT_BACKEND_URL=off`
  disables it). The bearer session is kept in the Keychain. `AccountSync`
  (`SeasonSync.swift`) merges three ways (`SeasonMerge`: last-synced base, device,
  server) and writes with the server's version check. This replaces the earlier
  "Clerk + D1 first" gate for iOS; swap the backend later without touching views.
- Service worker (`sw.js`, cache `curlplan-hifi-v2`): network-first navigations, purges legacy caches
- Inline SVG favicon (house ring); seed data drives all screens
- XSS safety via `esc()` on all rendered content
- Verified by `scripts/verify-app.js`

### Classic app (`classic/`)
- Single HTML entry (`classic/index.html`) + split assets under `classic/assets/`
- A build step and external dependencies are welcome whenever they help
- localStorage persistence (single JSON blob under `curlplan-v1`)
- Service worker (`classic/sw.js`) for offline support
- Schema migration via `migrateRaw()` switch
- Verified by `scripts/verify-split.js`

## Key Decisions

- All six views (Today, Calendar, Games, Practice, Ice Notes, Daily Planner) coexist in one file.
- All state stored under a single localStorage key as one JSON blob.
- Modal-based CRUD for all entity types. Demo data seeds on first load.
- XSS safety enforced via `escapeHtml()` on all rendered content.
- Rink memory system links ice conditions, lineups, and planner entries across views.

## Domain terminology (canonical)

Source of truth: Notion **"Curling terminology definitions"** (created 2026-06-23) —
https://app.notion.com/p/388255fc8f4480798117dbcaa1f31b0e. Use these terms exactly;
they exist to prevent naming collisions across clubs, teams, and events.

| Term | Definition (Curl-plan) | Notes |
|------|------------------------|-------|
| **Club** | The facility + the org that operates it, including members. | e.g. "Broomstones (Boston)". This is what the UI means by a venue. |
| **Team** | A competitive entry in a league/bonspiel. Always referable by **skip** name; may also carry an event nickname. | Multiple teams per club are normal. |
| **Rink** | The 4-person **lineup** (rostered unit of play). | First-class object, distinct from Team. **"Rink" is NOT the ice surface** — that's a Sheet. A team's rink can change without changing team identity. |
| **Sheet** | The physical playing surface (one "lane" of ice). | Use for facility scheduling and draw assignments. |
| **Bonspiel** | A tournament event, usually with a unique name. | Contains many team entries; multiple teams from one club allowed. |

- **Identity model:** Club ≠ Team. A team is referred to by its **skip**; its rink
  (lineup) is attached to the team and can change. A bonspiel holds many team entries.
- **Display naming** (when collisions matter): `{Club short} · {Skip}` — e.g.
  `Broomstones · Hsllo`. Disambiguate by appending `· {Season}` / `· {Event}` / `· {Team ID}`.
  Helper: `teamLabel(club, skip)` in `index.html`.
- **Migration note:** older copy used "rink" to mean the venue. The root app now uses
  **Club** for venue and reserves **Rink** for the lineup. The classic app's **user-facing
  terminology is now canon-aligned** (2026-07): venue-sense "rink" → **Club** across labels,
  placeholders, headings ("Rink Memory" → "Club Memory"), search copy, empty states, the
  "Top Club Split" insight, and the demo seed venue name — audited per-site so the
  lineup/sheet senses were preserved. **Internal identifiers are deliberately retained**
  (`rinkId`, `rinks`, `rinkConditionEntries`, `getRinkById`, element ids `pg-rink`/`gm-rink`/
  `ice-rink`, CSS `rink-profile-card`): they are foreign-key-bearing schema fields exercised
  by import/export round-trips in an **archived** app, so renaming them would need a
  `SCHEMA_VERSION` 5 migration with real data-loss risk for zero user-facing benefit. That
  schema-field rename is intentionally **deferred** — do it as a dedicated, fixture-tested
  change if the classic app is ever un-archived, not bundled into a terminology pass.

## Single source of truth (season seed)

The demo season (curlers, stops, spiels, feed, `me`) lives in **`data/season-seed.json`**
and is the ONLY place to edit it. `scripts/gen-seed.js` regenerates both apps from it:

- `ios/CurlPlan/Seed.generated.swift` — native seed baseline (`enum Seed`)
- the marker-delimited `SEED` block inside `index.html` — web seed baseline
- `ios/CurlPlan/Clubs.generated.swift` + the `CLUBS` block in `index.html` — a shared
  club vocabulary generated from `data/curling-clubs.json` (used by the create pickers)

Workflow: edit `data/season-seed.json` (or `data/curling-clubs.json`) → run
`node scripts/gen-seed.js` → commit. **Never hand-edit the generated blocks/files.**
CI runs `node scripts/gen-seed.js --check` and fails if they're stale. This is the
mechanism that keeps the web and iOS apps from drifting — the root cause of the old gap.

`scripts/verify-parity.js` (also in CI) asserts each parity capability exists on BOTH
platforms; add a capability to one side without the other and CI fails.

## Web ⟷ iOS parity

As of 2026-07-06 the native iOS port is at **functional parity** with the web Hi-Fi app:
accounts/auth, per-account persisted state (likes, follows, joins, posts, visits, ice
reads, reviews, threads), stop contributions, messaging threads, note/result/review
compose, interactive likes, spielId-unified registration, personalized Passport with
derived stats, functional search, and create-spiel/curler — plus Following/Discover on
both. The full plan is in [docs/IMPLEMENTATION_PLAN_2026-07-06_ios-web-parity.md](docs/IMPLEMENTATION_PLAN_2026-07-06_ios-web-parity.md).
All Swift was authored on Windows. The **compile pass is done and green**: the `ios` CI
job (macos-15, Xcode 16.4) regenerates the project and runs `xcodebuild build`, `swift test`
(SwiftPM `CurlPlanCoreTests`), and `xcodebuild test` (`CurlPlanTests` — Store + Merge)
on main pushes and pull requests to main. The [screenflow evidence](docs/curlplan-ui-screenflow-evidence-2026-06-26.md) records execution on the CurlPlan Audit iPhone 17 simulator under iOS 26.5. That run covers the scenarios and revision in its receipt. Current-revision, physical-device and untested interactive flows require their own evidence.

## Product tag

`[CurlPlan]`

## Architecture

Root = the Hi-Fi app. The sections below (Views, Key data collections)
describe the **classic** app under `classic/`.

- Single-file HTML app (`classic/index.html`)
- Build step and dependencies optional — add them when useful
- localStorage for persistence (a backend/db can replace or back it)
- Export/import via JSON

## Logging tier

**Medium app** — use inline `createLogger('[CurlPlan]')` helper when logging is needed.

## Key data collections

| Collection | Storage key      | Purpose                        |
| ---------- | ----------------- | ------------------------------ |
| events     | `curlplan-v1`    | Calendar events (all types)    |
| games      | `curlplan-v1`    | Game logs with shot % tracking |
| practice   | `curlplan-v1`    | Practice session logs          |
| notes      | `curlplan-v1`    | Ice condition notes per rink   |
| planner    | `curlplan-v1`    | Daily game planner state       |

All collections share one localStorage key as a single JSON blob.

## Views

1. **Today** — dashboard with stats, next event, planner snapshot, timeline, latest notes
2. **Calendar** — event queue, month snapshot (placeholder), event detail
3. **Games** — game log + performance stats
4. **Practice** — session log + drill focus summary
5. **Ice Notes** — club condition log + club memory (canon: venue = Club)
6. **Daily Planner** — pre-game planning and post-game reflection

## Conventions

- All HTML rendering uses `escapeHtml()` for XSS safety
- Modal-based CRUD for all entity types
- Demo data seeds on first load or reset
- Filter + search available on calendar view

## Documentation Maintenance

- **Issues**: The existing issue register and dated sessions are in [project history](docs/agent-history.md). Issue 002 is recorded as deferred. Verify the current issue state before acting.
- **Session closeout.** Record the shared daily repository entry under COMMS-1–5, except for explicit read-only or no-write tasks. Save a continuity log under COMMS-6 only when Dave asks.

## Session naming

Follow [Status Naming](https://github.com/DaveHomeAssist/skills/blob/master/status-naming.md), the canonical authority for the format, emoji registry, phases, time semantics and exceptions.

`emoji | Project/Category | Phase | Title | MM-DD`

Phase is Research, Design, Build, Audit or Scheduled. MM-DD is the session's creation date in America/New_York and never changes; traffic lights and "→ state" clauses never go in the title.

Preserve Dave's manual titles and protected or uncertain sessions. Status belongs in the body; status changes do not authorize renames or Notion writes. Local instructions extend this rule only through a named, purposeful exception; they do not maintain a competing format.
