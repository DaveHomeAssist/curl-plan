# CurlPlan issue and session history

Historical entries extracted from the root project guide on 2026-12-15. The [current guide](../CLAUDE.md) owns working instructions.

## Issue Tracker

| ID | Severity | Status | Title | Notes |
|----|----------|--------|-------|-------|
| 001 | P1 | resolved | Service worker cache not updating on edits | Created sw.js with CACHE_NAME curlplan-sw-v4; registered in bootstrap.js |
| 002 | P2 | deferred | is-working button class triggers but does not clear | Add setTimeout clear to markWorking() |
| 003 | P1 | resolved | importData fails on legacy schema versions | Added migrateRaw() switch in core.js; called in importData before normalizeState |
| 004 | P2 | resolved | Quick capture and next pass UX work remain | Planner prep, lineup, and bonspiel workflows are now live |
| 005 | P1 | resolved | iOS SwiftUI port ships read-only: create actions unwired, no persistence | Native `ios/` port rendered seed data only; `Store.toggleFollow` was the sole mutation. RESOLVED across 3 passes (xcodebuild green each pass, runs on iPhone 17 / iOS 26.5): P1 wired New Spiel / New Result / New Curler sheets + `Store.addSpiel/addResult/addCurler` + reusable `CreateScaffold`/`CPField`/`CPChips`; P2 fixed the dead CTAs — Spiels "Details" → `SpielDetailSheet` with RSVP (`setSpielStatus`), Locker "I'm in" → working toggle, Curler "Message" → `ShareLink`, Roster + Locker search wired to live filters; P3 added `Codable` to the mutable models + `Persist`/UserDefaults round-trip so creates and follow-state survive relaunch. Deferred (feature stubs, not dead CTAs): Locker "Discover" tab, "All"/"+ All" see-all links, result social row. Tracked from status run RUN-20260621-1118. |
| 006 | P1 | resolved | iOS port lagged the web app by two feature passes | Closed via the 2026-07-06 parity effort (Phases 0–7). iOS rebuilt on a per-account Store with the full social/contribution layer, auth, personalized Passport; web + iOS now generated from one seed (data/season-seed.json) with a CI parity gate. Locker "Discover" is now a working Following/Discover filter on both. Remaining: Mac Xcode compile/run pass (authored on Windows); wire a test target for CurlPlanTests. |

## Session Log

[2026-03-18] [CurlPlan] [docs] Add AGENTS baseline
[2026-03-18] [CurlPlan] [feat] Add dynamic issue tracker with full CRUD
[2026-03-18] [CurlPlan] [refactor] Align issue schema to ecosystem standard (P1/P2/P3, open/in-progress/resolved/deferred, 3-digit IDs)
[2026-03-18] [CurlPlan] [refactor] Elevate visual system with serif token, house ornament, and surface tiers
[2026-03-18] [CurlPlan] [feat] Replace emoji empty states with inline SVG icon set
[2026-03-18] [CurlPlan] [refactor] Reduce secondary hover lift and add local ownership brand line
[2026-03-18] [CurlPlan] [feat] Add schema v4 rink memory foundation with planner record migration
[2026-03-18] [CurlPlan] [feat] Surface compact rink profile cards across dashboard planner and event detail
[2026-03-18] [CurlPlan] [feat] Add structured planner goals and post game review ratings
[2026-03-18] [CurlPlan] [refactor] Link planner summaries and report output to review status
[2026-03-18] [CurlPlan] [feat] Add event linked lineup editor with preset save and load
[2026-03-18] [CurlPlan] [refactor] Carry lineup links into game saves and printed reports
[2026-03-19] [CurlPlan] [feat] Add bonspiel parent records with travel roster and budget fields
[2026-03-19] [CurlPlan] [feat] Render grouped bonspiel dashboards and linked draw context in calendar
[2026-06-21] [CurlPlan] [feat] Implement Hi-Fi "Passport + Locker Room" concept as a navigable single-file app
[2026-06-21] [CurlPlan] [refactor] Promote Hi-Fi app to root; archive original planner to classic/ (history preserved)
[2026-06-21] [CurlPlan] [feat] Network-first sw.js (curlplan-hifi-v1) purges legacy v5 cache on activate
[2026-06-21] [CurlPlan] [test] Add verify-app.js for root app; retarget verify-split.js at classic/; CI runs both
[2026-06-21] [CurlPlan] [fix] SWs whitelist each other's cache (origin-wide CacheStorage); rename classic cache to curlplan-classic-v6
[2026-06-21] [CurlPlan] [fix] Repath tests/ stress harness to classic/assets; retarget how-to-guide and BRAND_BIBLE doc paths to classic/
[2026-06-21] [CurlPlan] [feat] Add native SwiftUI port under ios/ (Xcode project, 6 screens, house-ring system, Ice/Arena theming)
[2026-06-22] [CurlPlan] [feat] iOS port: wire create actions (New Spiel/Result/Curler) + Store add methods + CreateScaffold/CPField/CPChips
[2026-06-22] [CurlPlan] [fix] iOS port: fix dead CTAs — Spiels Details RSVP sheet, Locker "I'm in" toggle, Curler Message→Share, Roster+Locker search
[2026-06-22] [CurlPlan] [feat] iOS port: Codable models + UserDefaults persistence so creates and follow-state survive relaunch (resolves #005)
[2026-06-23] [CurlPlan] [feat] Add curlplan-hifi-state-v1 persistence layer for the Hi-Fi app (follows, likes, joins, posts, visits, reviews, ice reads, threads) with seed+store derivations
[2026-06-23] [CurlPlan] [feat] Back the prototyped social actions: persistent follow graph, likes (toggle+count), bonspiel register/withdraw across Spiels + feed
[2026-06-23] [CurlPlan] [feat] Add compose flow (result/review/note) posting to the Locker Room feed via a reusable action sheet
[2026-06-23] [CurlPlan] [feat] Add stop-detail submissions — log visit, add community ice read, write review — rendered back on the stop
[2026-06-23] [CurlPlan] [feat] Add local message threads per curler (saved on device; server-backed delivery to follow)
[2026-06-23] [CurlPlan] [docs] Purge the inherited no-backend/no-dependency rule repo-wide; reverse it to an explicit pro-dependency/backend engineering policy
[2026-06-23] [CurlPlan] [docs] Add canonical Domain terminology section (Club/Team/Rink=lineup/Sheet/Bonspiel) from the Notion terminology page
[2026-06-23] [CurlPlan] [refactor] Align Hi-Fi app terms to canon: venue "rink" → Club (telemetry, profile, reviews, compose); reserve "Rink" for lineup; add teamLabel/clubShort/initialsOf
[2026-06-23] [CurlPlan] [feat] Add accounts/auth (curlplan-hifi-auth-v1): sign-up/sign-in/sign-out, demo session, auth-gated render, identity-derived me; backend-ready seam (Clerk-ready)
[2026-07-03] [CurlPlan] [fix] Scope the social store per session (curlplan-hifi-state-v1:<userId|demo>, legacy blob migrated to demo) — ends cross-account post/thread/review leaks and author:"me" re-attribution
[2026-07-03] [CurlPlan] [fix] Auth flow UX: honor boot deep links after sign-in (enterApp), preserve typed form fields across error re-renders (authDraft), carry compose body across type switches, clear stale hash on sign-out
[2026-07-03] [CurlPlan] [fix] Posts persist at:Date.now() rendered via fmtAgo (legacy time labels still honored); withdraw reverts to seed spiel status (delete override) instead of hardcoding "Watching"; feed spiel card uses a real spielById lookup
[2026-07-03] [CurlPlan] [fix] Real accounts get live derivedStats() (clubs/prov from visits, games/win from result posts) instead of Dana Mercer's demo telemetry; season eyebrow demo-gated
[2026-07-03] [CurlPlan] [fix] iOS: spiel avatars resolve curler initials via store.curler(_:) (were blank circles); align terms to canon (RINK REVIEW→CLUB REVIEW, rinks/sharedRinks→clubs/sharedClubs); extract shared StatCell into Components.swift
[2026-07-03] [CurlPlan] [refactor] Web polish pass: scroll-preserving render({keepScroll}) + in-place like toggle, sendMessage appends a bubble (no sheet rebuild), loadStore sanitization (clamped stars, array guards), postHead/postActions/starsRow/submissionCard/addStopEntry/readJSON dedup, viewAuth added to verify-app required tokens
[2026-07-03] [CurlPlan] [perf] iOS: PebbleOverlay draws one accumulated Path (was ~1k fills per redraw); RootView keeps all four tab NavigationStacks alive (opacity-switched) so pushed routes + scroll survive tab changes — needs an Xcode compile pass (authored on Windows)
[2026-07-03] [CurlPlan] [fix] Passport personalized for real accounts (isRealAccount): recent stops derive from own visits (visitedStops) with an empty state; "here now" chip + here-pin dropped; map tally reads "N STOP(S) LOGGED"/"NEW SEASON" — demo session keeps the seed map
[2026-07-06] [CurlPlan] [perf] Web store: hot writes (likes/follows) debounce via saveStoreSoon (key captured at enqueue, flushed on account switch + pagehide/visibilitychange); content writes stay synchronous
[2026-07-06] [CurlPlan] [feat] Web store schema v3: LWW maps (follows/likes/joins) carry {v,at} so the shared CRDT merge (src/merge.js) converges; loadStore migrates flat v1/v2 entries (at:0) — proven commutative/idempotent + LWW/OR-set correct against the real merge
[2026-07-06] [CurlPlan] [feat] Sign-up Home club wired to the 166-club datalist (CLUB_SUGGESTIONS from data/curling-clubs.json) — autocomplete, still free-text
[2026-07-06] [CurlPlan] [refactor] Classic app terminology → canon: venue-sense "rink" → Club across UI (labels, placeholders, Rink→Club Memory, Top Club Split, empty states, demo seed venue); lineup/sheet senses + FK schema identifiers (rinkId/rinks/rinkConditionEntries) deliberately retained (see Migration note)
[2026-07-06] [CurlPlan] [build] Phase 0 — single source of truth: data/season-seed.json + scripts/gen-seed.js generate both apps (Seed.generated.swift + web SEED block) and a shared club vocab (Clubs.generated.swift + CLUBS block) from data/curling-clubs.json; CI gains seed --check staleness gate, verify-parity.js, and a macOS iOS build job
[2026-07-06] [CurlPlan] [feat] Phase 1 — iOS state/data-layer rebuild: unified Post model, per-account AppState (follows/likes/joins/posts/visits/reviews/iceReads/threads) with tolerant Codable, identity/auth (SHA-256, backend-ready seam), derived stats, timestamps, spielId, legacy-blob migration, UserDefaults.defaults test seam
[2026-07-06] [CurlPlan] [feat] Phase 2 — iOS StopDetailView contributions: log visit / ice read / write review sheets + community lists, follow state routed through the store
[2026-07-06] [CurlPlan] [feat] Phase 3 — iOS interactive likes (persisted), feed spiel registration unified with the Spiels tab via spielId, relative timestamps (RelativeTime.ago)
[2026-07-06] [CurlPlan] [feat] Phase 4 — iOS compose sheet (note/result/review) replaces result-only; per-curler MessageThreadView restores Message as primary (Share kept secondary)
[2026-07-06] [CurlPlan] [feat] Phase 5 — iOS AuthView (sign in/up/demo, pw meter), auth-gated RootView, Settings account row + sign out, personalized Passport (derived stats, visited stops, empty state, demo-only map chrome)
[2026-07-06] [CurlPlan] [feat] Phase 6 — web backports: functional Locker + Roster search (focus-preserving list re-render), create-spiel/curler sheets with club datalist, Following/Discover made functional on BOTH platforms
[2026-07-06] [CurlPlan] [test] Phase 7 — scripts/verify-parity.js (12 capabilities, CI-gated), ios/CurlPlanTests/StoreTests.swift; docs refreshed (READMEs, CLAUDE.md)
[2026-11-23] [CurlPlan] [fix] Move the Verify ios job off the retired macos-14 runner onto macos-15 with Xcode 16.4 pinned
[2026-12-22] [CurlPlan] [fix] Audit #6 Passport stats polish: 0-game WIN shows —, single-club headline drops coast to coast, US seasons show MI, visit/stop subtitles show city
[2026-12-22] [CurlPlan] [feat] Settings profile edit after onboarding, sign-out confirmation that season data remains on the device, and Settings sheet title (Audit #8 / Q-009)
[2026-12-22] [CurlPlan] [docs] Q-020 E1/E2 account foundation pass/gap audit (`docs/account-e1-e2-audit.md`); local fixtures only
[2026-12-22] [CurlPlan] [fix] Web: back from a screen opened at the bare URL returns to the Passport instead of staying put
[2026-12-22] [CurlPlan] [fix] iOS club page: a visit, ice or review form reopened right after "Discard draft" starts fresh instead of bringing the old fields back
[2026-12-22] [CurlPlan] [feat] Demo Passport and season map share one set of totals, with a DEMO badge on every tab (Audit #7 / Q-008)
[2026-12-22] [CurlPlan] [feat] Season map: empty-filter message with Show all, route and Timeline follow the filter, first view keeps pins clear of the controls (Audit #10 / Q-011)
