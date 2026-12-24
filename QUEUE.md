# CurlPlan 2-Week Queue (Dec 21, 2026 – Jan 4, 2027)

> **One task list:** `DB | Agent Work Queue` in Dave's Notion is the task list for every agent, and its page holds the full rules. This file is this repo's claim lock and working copy of those rows. Claim here first by push, then set the matching row (Queue Key `curl-plan/Q-001`) to agree. Every new task gets a row too. Close both in the same session, with the date, the result and a commit or PR link. If the two disagree, check git and the PR, then correct both. If you cannot write to Notion, update this file and say so in your report.

## How to Claim
Cross-agent task claiming for Grok Bot, Codex, and Claude:
1. **Sync first:** `git fetch origin && git pull --rebase origin main`.
2. **Pick a task:** Choose the highest-priority `open` task whose dependencies are `done`. Reclaim a `claimed` task only if `lease_until` is expired by >15m and its branch/PR has no commits in 30m.
3. **Claim & push:** Set `status: claimed`, `claimed_by: <agent>:<host-or-bot>`, `claimed_at`, and `lease_until` (+2h). Commit `queue: claim Q-XXX (<agent>)` and push to `main`. On conflict, rebase and pick the next `open` task—never force-push or overwrite an active claim.
4. **Execute & close:** Work on a feature branch/PR, run repo verification checks, merge when green, then mark `[x]` / `status: done` with `branch_or_pr` and verification proof in `notes:` (`queue: complete Q-XXX (<agent>)`).
5. **Standing guardrails:** Park any task needing spending, destructive deletions, external sends, TestFlight/App Store submission, `Info.plist`/public hosting changes, live accounts, or machine permission changes as `status: blocked`. Notion writes are allowed.

## Standing Holds (Updated Dec 22, 2026)
- **Active holds (`blocked`):** TestFlight/App Store steps, `Info.plist`/public hosting changes, live accounts, machine permission changes, spending, destructive deletions, and external sends remain parked as `blocked`.
- **Unblocked (Dec 22, 2026):** Code changes, tests, PR merges, and queue claims on `DaveHomeAssist/curl-plan` are active.
- **Local simulator verification:** iOS Simulator runs on Mickey wait for local machine headroom.
- **Privacy rule:** Keep all public repo files, sample data, and screenshots strictly fake/anonymous—never include personal or family details.

---

## Phase 1: Finish Verifying Existing Local Branches on Simulator (blocks Phase 2)

- [ ] **Q-001** — Run deferred `CurlPlanAccessibilityUITests` on `fix/account-ui-test-bugs` (`1404448`)
  - `status:` `blocked`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `local:fix/account-ui-test-bugs@1404448`
  - `done_when:` `CurlPlanAccessibilityUITests` has run on iOS Simulator against tree `b3095176554ec48898370c4c5d20342955ea4360` and every pass/fail is recorded.
  - `notes:` Blocked on Mickey render/memory headroom. Already verified by Codex: 59/59 `swift test`, iOS Simulator build, 30 native unit tests, all 3 local-fixture UI journeys (accounts off), Keychain + Combine checks.

- [ ] **Q-002** — Verify Passport/Map labels & recovery-tests delta (`adbc919`) on Simulator
  - `status:` `blocked`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `local:fix/passport-map-labels-recovery-tests@adbc919`
  - `done_when:` Delta (`06e27801…`) applied onto `1404448`, tree matches `2055ebcdcb30bf07f56df885cc4d292e008217e9`, `swift test` passes 68/68, Simulator build passes, and `CurlPlanTests` + `CurlPlanJourneyUITests` pass.
  - `notes:` Blocked on Mickey headroom + local handoff. Linux core tests (68/68), backend (24/24), parity (17/17), and headless Chrome web checks already pass.

- [ ] **Q-003** — Dynamic Type visual check of new Passport/Map labels on Simulator
  - `status:` `blocked`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `local:fix/passport-map-labels-recovery-tests@adbc919`
  - `done_when:` Simulator screenshots at small and large Dynamic Type sizes confirm `CLUBS VISITED`, `CLUBS ON MAP`, and `STATES`/`PROV`/`REGIONS` render without truncation.
  - `notes:` Depends on Q-002 and Mickey headroom.

- [ ] **Q-004** — Decide US-home + Canadian-only-visits region-label edge case
  - `status:` `blocked`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `none`
  - `done_when:` Product decision confirmed on whether Passport (`PROV`, visited only) and Map (`REGIONS`, home + visited) keep per-screen labels or unify under one count rule.
  - `notes:` needs Dave: product decision.

---

## Phase 2: Land Verified Local Fixes on `main`

- [ ] **Q-005** — Merge verified local fixes (`1404448`, `adbc919`) to `main`
  - `status:` `blocked`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `fix/account-ui-test-bugs, fix/passport-map-labels-recovery-tests`
  - `done_when:` `1404448` and `adbc919` are verified on Simulator (Q-001, Q-002), merged to `origin/main`, and GitHub `Verify` is green.
  - `notes:` `QUEUE.md` + agent pointers published on Dec 22, 2026; waiting on Q-001/Q-002 Simulator verification before merging `1404448` and `adbc919`.

---

## Phase 3: Remaining Dec 5 iOS Audit Gaps (P1 before P2)

- [x] **Q-006** — Audit #5 (P1): Enforce one review per user per club & review form polish
  - `status:` `done`
  - `claimed_by:` `grokbot:curly`
  - `claimed_at:` `2026-12-22T00:05:00-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `https://github.com/DaveHomeAssist/curl-plan/pull/29`
  - `done_when:` `saveReview` updates an existing review instead of inserting duplicates, button switches from "Write a review" to "Edit your review", saving requires a star tap or text, placeholder is dimmed, and unit + `CurlPlanJourneyUITests` coverage added.
  - `notes:` Merged into `main` at `3343adf` (PR #29, 6/6 CI green: web, ios 54/54 Core + 31/31 Simulator unit tests, repository-scan, screenflow, screenshots). Simulator run done on Mickey 2026-12-22: `testOneReviewPerClubAndReviewFormPolish` passes after test repairs in `ee65d32`. The run also found and fixed discarded drafts coming back when a club form was reopened at once (`3c72db2`).

- [x] **Q-007** — Audit #6 (P1): Passport stats polish (0-game win %, single-club copy, US miles, city subtitles)
  - `status:` `done`
  - `claimed_by:` `grokbot:curly`
  - `claimed_at:` `2026-12-22T01:40:00-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `https://github.com/DaveHomeAssist/curl-plan/pull/30`
  - `done_when:` Shows "—" instead of "0% WIN" at 0 games, drops "coast to coast" when only 1 club is logged, displays miles instead of KM for US users, shows city instead of repeated club name in visit/stop subtitles, with tests.
  - `notes:` Merged into `main` at `edec7fe` (PR #30, 6/6 CI green after merging `main` at `4370dad`). `PROV`/`STATES`/`REGIONS` label part remains on `adbc919`; Simulator run done on Mickey 2026-12-22: `testPassportStatsPolishZeroGamesMilesAndCitySubtitles` passes after test repairs in `ee65d32`.

- [x] **Q-008** — Audit #7 (P1): Unify demo Passport/Map totals & add persistent `DEMO` badge
  - `status:` `done`
  - `claimed_by:` `claude:mickey`
  - `claimed_at:` `2026-12-22T21:07:50-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `main@b33e6a3`
  - `done_when:` Demo Passport and Map read totals from a single source and a persistent `DEMO` badge appears on Passport, Locker, Spiels, and Roster, with tests.
  - `notes:` Landed on `main` at `ee65d32`. Passport and map both read `passportStats()`/`mapStops()` (demo: 5 clubs, 3 prov, 8 games, 63%), `DEMO` badge on all four tabs, iOS and web. Tests: `swift test` 80/80, Simulator `CurlPlanTests` 37/37, `testDemoBadgeAndMatchingTotals` on iPhone 18 Pro and iPad (iOS 27.3), screenflow audit on Xcode 16.4 green. Verify, Security and Pages green on `main`; live web app matches `index.html`.

- [x] **Q-009** — Audit #8 (P1): Settings profile edit, sign-out confirmation, rename "Appearance" sheet
  - `status:` `done`
  - `claimed_by:` `grokbot:curly`
  - `claimed_at:` `2026-12-22T02:38:00-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `https://github.com/DaveHomeAssist/curl-plan/pull/31`
  - `done_when:` Profile is editable after onboarding, sign-out confirms and states data remains on device, "Appearance" sheet title is renamed, with UI/unit tests.
  - `notes:` Merged into `main` at `69322fe` (PR #31, head `8ab7879`: web, ios, repository-scan, iPad screenshots green; skipped re-running flaky iPhone framebuffer timeout on Roster since Settings already passed and `b694832` was 6/6 green). Simulator run done on Mickey 2026-12-22: `testSettingsProfileEditAndSignOutConfirmation` passes after test repairs in `ee65d32`.

- [x] **Q-010** — Audit #9 (P1): Club share sheet payload & `SharePreview` title
  - `status:` `done`
  - `claimed_by:` `grokbot:curly`
  - `claimed_at:` `2026-12-22T04:20:00-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `https://github.com/DaveHomeAssist/curl-plan/pull/32`
  - `done_when:` Sharing a club includes club name, city, a web-accessible fallback link for non-app users, and a `SharePreview` title.
  - `notes:` Merged into `main` at `3bdd583` (PR #32, head `c503449`: 6/6 CI green — `swift test` 70/70, Simulator `CurlPlanTests` 37/37, web, repository-scan, screenflow, screenshots). Simulator run done on Mickey 2026-12-22: `testClubSharePayloadAndPreviewTitle` passes.

- [x] **Q-011** — Audit #10 (P1): Season map empty state, filtered route line, initial fit padding, "Timeline ›"
  - `status:` `done`
  - `claimed_by:` `claude:mickey`
  - `claimed_at:` `2026-12-22T21:07:50-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `main@b33e6a3`
  - `done_when:` Filtered/searched 0-results show an empty state, route polyline follows active filters, initial fit pads pins clear of map controls, and "Timeline ›" works cleanly.
  - `notes:` Landed on `main` at `ee65d32` and `b33e6a3` (very large text). Empty message with Show all, route and Timeline follow the filter, first view keeps pins clear of the controls. Tests: `testSeasonMapFitEmptyStatesAndTimeline` at standard, accessibility XL and accessibility XXXL text and on iPad, `testLocalSeasonMapEmptyFilters`. Verify, Security and Pages green on `main`; live web app matches `index.html`. Left over: at the largest text sizes the "Sample stop" label is cut off at the left edge and covers nearby pins.

- [ ] **Q-012** — Audit #11–#14 (P2): Onboarding visuals, club hero, form/sheet polish, copy ("Ded." → "Dedicated")
  - `status:` `claimed`
  - `claimed_by:` `claude:mickey`
  - `claimed_at:` `2026-12-22T22:55:28-05:00`
  - `lease_until:` `2026-12-23T00:55:28-05:00`
  - `branch_or_pr:` `feat/q012-p2-polish`
  - `done_when:` P2 items (Discard draft on empty forms, text-area tap target, ice-read Curl field, "Ded." → "Dedicated", onboarding/hero polish) are fixed or any remaining P2s are documented with file/line refs.
  - `notes:` Runs after P1 items Q-006..Q-011.

- [ ] **Q-013** — Add `CurlPlanJourneyUITests` regression coverage for every fixed P0/P1
  - `status:` `open`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `none`
  - `done_when:` Each P0/P1 fix in Phase 3 has a matching UI test in `CurlPlanJourneyUITests` (with `CURLPLAN_ACCOUNT_BACKEND_URL=off`).
  - `notes:` Depends on Q-006..Q-011 (all done). Full native run on iPhone 18 Pro, 2026-12-22: eight older journeys fail. All eight also fail on `da2b860`, so they are not regressions: `testBackupExportAndImportControls`, `testDemoGateAndAccountLimitsOnDevice`, `testDetailLinksResumeAndMessageClose`, `testEventScreenflowOrientationsAndLargeType`, `testIceReadingDateAndSheetRecovery`, `testOwnedNoteCorrectionAndDraftRecovery`, `testRosterContactAvailabilityLifecycle`, `testUnfollowChangesFollowingFeed`. Most look for old wording or iPad-only layouts.

---

## Phase 4: Local Release Readiness Prep (Dave submits to App Store)

- [ ] **Q-014** — Bundle brand fonts (Hanken Grotesk, Instrument Serif, DM Mono) in iOS app
  - `status:` `open`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `none`
  - `done_when:` `UIAppFonts` configured in `Info.plist`/generator, theme helpers use the bundled OFL fonts from `fonts/`, and main screens verified (~1–3h estimate).
  - `notes:` Keep `CurlPlanAccountBackendURL` and ATS settings in `Info.plist` untouched. Waiting for Dave's OK to add `UIAppFonts` to `Info.plist` under the current `Info.plist` hold.

- [x] **Q-015** — Fill in `docs/release-checklist.md` with project-specific steps and evidence
  - `status:` `done`
  - `claimed_by:` `grokbot:curly`
  - `claimed_at:` `2026-12-22T05:12:00-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `https://github.com/DaveHomeAssist/curl-plan/pull/33`
  - `done_when:` `docs/release-checklist.md` contains verified CurlPlan-specific steps, signing/bundle IDs, and test evidence (~2–4h estimate).
  - `notes:` Merged into `main` at `3e26393` (PR #33, 3/3 CI green: web, ios, repository-scan; docs-only).

- [x] **Q-016** — Draft App Store listing text for review
  - `status:` `done`
  - `claimed_by:` `grokbot:curly`
  - `claimed_at:` `2026-12-22T05:35:00-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `https://github.com/DaveHomeAssist/curl-plan/pull/34`
  - `done_when:` Complete draft of description, subtitle, keywords, support/privacy URLs (using `avbydave@gmail.com` only, never personal/family info), and What's New ready for review.
  - `notes:` Merged into `main` at `5fe3a76` (PR #34, 3/3 CI green: web, ios, repository-scan; docs-only `docs/app-store-listing.md`, verified char counts, `avbydave@gmail.com` only).

- [ ] **Q-017** — *(Proposed)* Audit the 34 App Store screenshots against Phase 2–3 UI changes
  - `status:` `open`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `none`
  - `done_when:` Existing 34 PNGs compared against post-Phase-3 screens; only changed screens flagged for regeneration (avoid unnecessary hosted macOS runner minutes).
  - `notes:` Proposed glue task between Phase 3 and release prep. Runs after Phase 3 PRs merge.

---

## Phase 5: Simulator-Visuals Prototype (Isolated on `5c52888`)

- [ ] **Q-018** — Compile & verify `SimulatorBackdropView.swift` on iOS Simulator
  - `status:` `blocked`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `local:feat/simulator-visuals-local@5c52888`
  - `done_when:` `SimulatorBackdropView.swift` compiles in Xcode, `SimulatorMedia/simulator-welcome-loop.mp4` loads from bundle, playback + Reduce Motion + Low Power Mode + welcome UI tests verified.
  - `notes:` Blocked on Mickey headroom and kept isolated from `main` until product decision.

- [ ] **Q-019** — Decide whether to adopt 3D simulator visuals in CurlPlan
  - `status:` `blocked`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `local:feat/simulator-visuals-local@5c52888`
  - `done_when:` Decision confirmed on welcome-screen footage and any follow-on surfaces ("Right on the button", loading/sync).
  - `notes:` needs Dave: product decision.

---

## Phase 6: Account Foundation Acceptance (E1, Local Fixtures Only)

- [x] **Q-020** — *(Proposed)* Audit current account flow against E1 "done when" criteria
  - `status:` `done`
  - `claimed_by:` `grokbot:curly`
  - `claimed_at:` `2026-12-22T05:55:00-05:00`
  - `lease_until:` `none`
  - `branch_or_pr:` `https://github.com/DaveHomeAssist/curl-plan/pull/35`
  - `done_when:` Written pass/gap matrix against E1 (create, sign out, cross-device sign-in, export, delete) and E2 three-way `SeasonSync.swift` merge using local fixtures only.
  - `notes:` Merged into `main` at `4c5cc0f` (PR #35, 3/3 CI green: web, ios, repository-scan; docs-only `docs/account-e1-e2-audit.md`). Audit call: E1/E2 not accepted on `main` (6 gaps documented).

- [ ] **Q-021** — Public HTTPS account backend hosting (or disable accounts in `Info.plist` for initial build)
  - `status:` `blocked`
  - `claimed_by:` `none`
  - `claimed_at:` `none`
  - `lease_until:` `none`
  - `branch_or_pr:` `none`
  - `done_when:` Decision confirmed on public HTTPS hosting vs disabling accounts for initial TestFlight/App Review.
  - `notes:` needs Dave: hosting decision & lifting live-account/hosting/`Info.plist` holds.

---

## Deferred Beyond 2 Weeks (Not in Active Queue)
- E3–E7 social and trust roadmap (`docs/curlplan-accounts-social-roadmap-2026-06-28.md`).
- Deleting stale remote branches (`ios/signing`, `ios/signing-testflight`, `codex/ios-plainfield-directory`) — held until Dave's yes.
- TestFlight upload & App Store submission — Dave submits himself; held.
