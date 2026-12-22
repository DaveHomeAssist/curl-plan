# Release checklist

Complete every field for a production release or integration merge. This copy is the CurlPlan-specific runbook for the native iOS app (`ios/`) plus the public web preview. Values below were read from the repository on 2026-12-22 against `main` at `60e798ccbcadcdaf3e699f1b51ba7770ca7f6707`. Re-read the owning files at release time; do not copy identifiers from memory.

Dave submits to App Store Connect himself. This document is repo prep only. It does not authorize TestFlight upload, App Review submission, `Info.plist` edits, public hosting changes, live-account use, or Notion writes.

Public-repo privacy rule: listing text, screenshots, support copy, and this checklist use `avbydave@gmail.com` only. Do not add any other email address, phone number, or family detail.

## How to use this checklist

1. Fill the identity block for the exact commit being released.
2. Run the local commands in [Local verification](#local-verification).
3. Confirm the CI gates in [CI workflow gates](#ci-workflow-gates) are green on that commit.
4. Clear every item in [Pre-submission blockers](#pre-submission-blockers) or record Dave's explicit decision.
5. Capture or re-audit screenshots per [Screenshot requirements](#screenshot-requirements).
6. Leave TestFlight and App Store Connect actions to Dave.

Status key used in the evidence tables:

| Status | Meaning |
| --- | --- |
| CI green | Passed on GitHub Actions for the named commit |
| Local Linux | Can run in this repo without Xcode |
| Mac / Simulator | Requires a local Mac with Xcode; not proven by Linux CI alone |
| Dave decision | Product, hosting, listing, or submission choice |
| Open | Not yet proven on the current `main` revision |

---

## Identity

| Field | Value | Source |
| --- | --- | --- |
| Product and version | CurlPlan iOS `MARKETING_VERSION = 1.0`, `CURRENT_PROJECT_VERSION = 4` | `ios/generate-xcodeproj.js`, `ios/CurlPlan.xcodeproj/project.pbxproj` |
| Release owner | Dave | `QUEUE.md` Phase 4: Dave submits to the App Store |
| Source branch | `main` (fill the release SHA below) | Repository default branch |
| Commit SHA | `________________` (release candidate). Baseline read for this checklist: `60e798ccbcadcdaf3e699f1b51ba7770ca7f6707` | `git rev-parse HEAD` |
| User-facing artifact | Signed `CurlPlan.app` / App Store archive for iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`, `IPHONEOS_DEPLOYMENT_TARGET = 17.0`) | `ios/generate-xcodeproj.js` |
| Bundle ID | `com.davehomeassist.CurlPlan` | `PRODUCT_BUNDLE_IDENTIFIER` in `ios/generate-xcodeproj.js` and `project.pbxproj` |
| Test bundle IDs | `com.davehomeassist.CurlPlanTests`, `com.davehomeassist.CurlPlanUITests` | same |
| Team ID | `43DPAZ2867` | `DEVELOPMENT_TEAM` in `ios/generate-xcodeproj.js` and `project.pbxproj`; also recorded in `docs/reviews/curlplan-journey-audit-2026-09-23.md` |
| Signing style | `CODE_SIGN_STYLE = Automatic` | `ios/generate-xcodeproj.js` |
| App Store Connect app ID | `6784026151` | Not stored in this repository. Confirm in App Store Connect against bundle ID `com.davehomeassist.CurlPlan` before upload. Public iTunes lookup for this ID and for the bundle ID returned `resultCount: 0` on 2026-12-22, which matches an unpublished listing. |
| URL scheme | `curlplan` (`curlplan://stop/<id>`, `curlplan://curler/<id>`) | `ios/CurlPlan/Info.plist`, `ios/README.md` |
| URL name | `com.davehomeassist.CurlPlan.detail` | `ios/CurlPlan/Info.plist` |
| Account backend key | `CurlPlanAccountBackendURL` = `http://dominic.tailae148c.ts.net:8787` | `ios/CurlPlan/Info.plist` |
| Disable accounts | Launch / test with `CURLPLAN_ACCOUNT_BACKEND_URL=off` or `-curlplan-account-backend-off` | `ios/CurlPlan/AccountRuntime.swift`, `ios/CurlPlan/Info.plist` comment |
| ATS exception | `dominic.tailae148c.ts.net` allows insecure HTTP; all other hosts keep default TLS | `ios/CurlPlan/Info.plist` |
| Privacy manifest | `ios/CurlPlan/PrivacyInfo.xcprivacy` (`NSPrivacyTracking` false; empty collected-data and accessed-API arrays) | file in repo; wired into the app target Resources phase |
| App icon | `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`; catalog at `ios/CurlPlan/Assets.xcassets/AppIcon.appiconset/` | `ios/generate-xcodeproj.js`, `CHANGELOG.md` 2026-10-04 |
| Schema or migration version | iOS backup envelope `curlplan-ios` version `1`; account season `schemaVersion` `3`; Classic `SCHEMA_VERSION = 4`; iOS persisted state key prefix `cp.state.v2:` | `ios/CurlPlan/Models.swift`, `ios/CurlPlan/AccountSocialContracts.swift`, `classic/assets/js/app/core.js` |
| Inputs and source timestamps | Season seed: `data/season-seed.json`. Club directory: `data/curling-clubs.json` (`count`: 166). Web preview lastmod in `sitemap.xml`: `2026-08-10`. | those files |
| Xcode / CI image | CI selects Xcode 16.4 on `macos-15`. Project floor is Xcode 15.4+ and iOS 17.0+. | `.github/workflows/verify.yml`, `ios/README.md` |

Stale signing branches `ios/signing` (`CURRENT_PROJECT_VERSION = 1`) and `ios/signing-testflight` (`CURRENT_PROJECT_VERSION = 3`) are behind `main` and are not the release source. `QUEUE.md` holds deletion of those branches until Dave says yes.

Fill at release time:

- Product and version:
- Release owner: Dave
- Source branch: `main`
- Commit SHA:
- User-facing artifact: signed CurlPlan iOS archive, version 1.0, build number confirmed unused in App Store Connect
- Schema or migration version: `curlplan-ios` v1 / season `schemaVersion` 3 / Classic `SCHEMA_VERSION` 4

---

## Public URLs and contact

| Surface | URL or value | Verified 2026-12-22 |
| --- | --- | --- |
| Public contact | `avbydave@gmail.com` | Required public contact for listing and support copy. `QUEUE.md` Q-016. |
| Web Hi-Fi preview | https://davehomeassist.github.io/curl-plan/ | Live GitHub Pages; `index.html` canonical URL; `README.md` |
| Classic planner | https://davehomeassist.github.io/curl-plan/classic/ | Live GitHub Pages |
| How-to guide | https://davehomeassist.github.io/curl-plan/docs/how-to-guide.html | Live; describes the Classic planner, not an App Store privacy policy |
| Support URL | Not present in this repository | `https://davehomeassist.github.io/curl-plan/support` returned 404 |
| Privacy policy URL | Not present in this repository | `https://davehomeassist.github.io/curl-plan/privacy` and `/privacy.html` returned 404 |
| Marketing URL | The GitHub Pages preview above is the only public CurlPlan URL in-repo | `sitemap.xml` lists only the root preview |

Q-016 drafts App Store listing text, including support and privacy URLs. Until those pages exist and Dave accepts them, Support URL and Privacy Policy URL are pre-submission blockers. Do not invent placeholder URLs.

The web preview is credential-free (`README.md`, `CLAUDE.md`). iOS accounts use a handle and password, never email (`CLAUDE.md`).

---

## Pre-submission blockers

Clear each row or record Dave's decision. Holds in `QUEUE.md` still apply: TestFlight/App Store steps, `Info.plist` / public hosting changes, and live accounts stay parked until Dave lifts them.

| Blocker | Why it blocks | What "cleared" looks like | Owner |
| --- | --- | --- | --- |
| Tailnet-only account backend | Shipped `Info.plist` points `CurlPlanAccountBackendURL` at cleartext `http://dominic.tailae148c.ts.net:8787`. That host exists only on the tailnet. App Review devices cannot reach it. | Dave chooses either public HTTPS hosting for `services/account-backend`, or disables accounts for the initial TestFlight / App Review build (`CURLPLAN_ACCOUNT_BACKEND_URL=off` / equivalent `Info.plist` change). Tracked as Q-021. Changing `Info.plist` or hosting is currently held. | Dave decision |
| ATS cleartext exception | `NSExceptionAllowsInsecureHTTPLoads` is set for `dominic.tailae148c.ts.net`. The plist comment says to replace this with TLS when the service is public. | Public HTTPS backend, or accounts disabled so the shipped build does not depend on the exception. | Dave decision |
| `Info.plist` wiring check | The app target sets `GENERATE_INFOPLIST_FILE = YES`. `ios/generate-xcodeproj.js` and `project.pbxproj` do not set `INFOPLIST_FILE`. Custom keys live in `ios/CurlPlan/Info.plist`. | On a Mac archive, inspect the built `CurlPlan.app/Info.plist` and confirm `CurlPlanAccountBackendURL`, `CFBundleURLTypes` / `curlplan`, and the ATS exception are present if accounts and deep links are meant to ship. This checklist does not change `Info.plist`. | Mac archive |
| Export compliance | `ITSAppUsesNonExemptEncryption` is not set in `Info.plist` or the project generator. | Dave answers App Store Connect's encryption question for the uploaded build. | Dave |
| Privacy nutrition labels vs manifest | `PrivacyInfo.xcprivacy` currently declares no tracking and empty collected-data / accessed-API arrays. Accounts, if enabled, send handle, password, and season data to the backend. | Dave confirms App Store privacy answers match the build that actually ships (accounts on with public HTTPS, or accounts off). | Dave decision |
| Support and privacy URLs | App Store Connect requires reachable Support and Privacy Policy URLs. Neither page exists on the current GitHub Pages site. | Public pages are published and use `avbydave@gmail.com` only. Q-016 drafts the listing copy; hosting changes stay held until Dave lifts them. | Dave / Q-016 |
| Mickey Simulator UI journey | `QUEUE.md`: iOS Simulator runs on Mickey wait for local machine headroom. Q-001 and Q-002 remain `blocked`. CI `Verify` runs Store + Merge unit tests, not the full `CurlPlanJourneyUITests` suite. | Current-revision Simulator journeys recorded on Mickey, including accounts-off runs where Q-013 requires `CURLPLAN_ACCOUNT_BACKEND_URL=off`. | Mac / Simulator |
| Hands-on audit gaps still open on `main` | Dec 5 audit (`docs/curlplan-ios-audit-gap-report-2026-12-05.md`) plus `QUEUE.md` Phase 3. Open PRs #29–#32 are not on `main` yet. Remaining open queue items include Q-008, Q-011, Q-012, Q-013. | Phase 3 P1 items landed or explicitly deferred by Dave before App Review. | Dave / queue |
| Brand fonts not bundled | `ios/README.md`: Instrument Serif, Hanken Grotesk, and DM Mono are not in the iOS target; the app uses system designs. Q-014 is open. | Fonts bundled, or Dave accepts system fonts for 1.0. Q-014 notes keep `CurlPlanAccountBackendURL` and ATS untouched. | Dave decision |
| Screenshot audit after UI changes | Q-017: compare the 34 App Store / review PNGs against post-Phase-3 screens. Do not dispatch hosted macOS screenshot workflows just to refresh unchanged shots. | Only changed screens regenerated; pixel check still passes. | Mac or existing CI artifacts |
| Accessibility / VoiceOver | Screenflow accessibility jobs are `continue-on-error`. Journey audit 2026-09-23 still required actual VoiceOver use. Dec 5 audit did not cover VoiceOver, large Dynamic Type, landscape, or iPad as a full pass. | Current-revision VoiceOver and Dynamic Type notes recorded on Simulator or device. | Mac / Simulator |
| Physical device | Journey audit 2026-09-23 recorded a later iPad launch; Dec 5 audit listed physical device as not covered. | Dave's device smoke pass on the release archive, or an explicit deferral. | Mac / device |
| Phase 1 local branches | Q-001 / Q-002 / Q-005: verified local fixes `1404448` and `adbc919` are not on `main`. | Simulator verification, then merge, or Dave defers those fixes past 1.0. | Mac / Simulator |
| Listing copy | Q-016 is still `open`. | Dave reviews description, subtitle, keywords, What's New, and URLs. | Dave |
| Dave submits | `QUEUE.md`: TestFlight upload and App Store submission are held; Dave submits himself. | Dave archives, uploads, and submits in App Store Connect. Agents do not perform those steps. | Dave |

---

## Local verification

Run from the repository root. Linux can run the Node gates. iOS compile, Simulator, archive, and signing need a Mac with Xcode.

### Linux / any Node 20 host

```bash
node scripts/gen-seed.js --check
node scripts/verify-app.js
node scripts/verify-split.js
node scripts/verify-parity.js
node scripts/verify-record-recovery.js
node scripts/verify-merge.js
node scripts/verify-api.js
make account-backend-verify
make feature-review
```

`make feature-review` maps changed paths through `scripts/feature_review_matrix_check.sh`. Docs under `docs/*.md` map to `docs-only`. The feature-review matrix itself (`docs/curlplan-feature-review-matrix-2026-06-27.md`) still names truth owners from a discarded model graph; `docs/IMPLEMENTATION_PLAN_2026-08-26_ios-xcode-pass.md` records that those Green ratings are not evidence about the shipping `Store`. Treat `make feature-review` as a path-mapping and claim-scan gate, not as App Store proof.

### Mac / Xcode (CI equivalents)

```bash
node ios/generate-xcodeproj.js
cd ios
xcodebuild build \
  -project CurlPlan.xcodeproj \
  -scheme CurlPlan \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO
```

```bash
swift test --scratch-path /tmp/curlplan-spm-build
```

```bash
cd ios
xcodebuild test \
  -project CurlPlan.xcodeproj \
  -scheme CurlPlan \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -only-testing:CurlPlanTests \
  CODE_SIGNING_ALLOWED=NO
```

Journey and accessibility suites are **not** part of `.github/workflows/verify.yml`. Run them on Mickey when the Simulator is free:

```bash
cd ios
xcodebuild test \
  -project CurlPlan.xcodeproj \
  -scheme CurlPlan \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -only-testing:CurlPlanUITests/CurlPlanJourneyUITests \
  CODE_SIGNING_ALLOWED=NO
```

Q-013 requires journey coverage with `CURLPLAN_ACCOUNT_BACKEND_URL=off`. The current screenflow workflow does not set that environment variable; set it in the local UI-test scheme or runner environment when proving the accounts-off path.

Archive / signing (Dave, Mac only; not for agents to upload):

```bash
xcodebuild archive \
  -project ios/CurlPlan.xcodeproj \
  -scheme CurlPlan \
  -destination 'generic/platform=iOS' \
  DEVELOPMENT_TEAM=43DPAZ2867 \
  -allowProvisioningUpdates
```

After archive, confirm version `1.0`, build `4` (or a higher unused App Store Connect build number), bundle ID `com.davehomeassist.CurlPlan`, team `43DPAZ2867`, app icon / `CFBundleIconName`, and `PrivacyInfo.xcprivacy` inside the archive.

Record:

- Test, lint, and build commands:
- Accessibility proof: keyboard, VoiceOver, 200% zoom, contrast, target size, reduced motion
- Security proof: dependency, secret, configuration, and authorization checks

---

## CI workflow gates

| Workflow | File | When it runs | Required jobs |
| --- | --- | --- | --- |
| Verify | `.github/workflows/verify.yml` | Push and pull request to `main` | `web` (ubuntu-latest, Node 20) and `ios` (macos-15, Xcode 16.4) |
| Security baseline | `.github/workflows/security.yml` | Push/PR to `main`, weekly Monday 09:17 UTC, `workflow_dispatch` | `repository-scan` (Trivy fs: vuln, secret, misconfig; HIGH/CRITICAL; ignore-unfixed) |
| iOS screenflow audit | `.github/workflows/ios-screenflow-audit.yml` | PRs that touch listed iOS/UI-test/screenshot paths; `audit/ios-screenflow-*` pushes; `workflow_dispatch` | `screenshots` matrix (`iphone-6.9`, `ipad-13`) and `screenflow` |
| GitHub Pages | GitHub Pages build and deployment | Push to `main` | Publishes the static web preview |

### Verify `web` steps

1. Feature review gate: `FEATURE_REVIEW_BASE=origin/<base> make feature-review` on pull requests
2. `node scripts/gen-seed.js --check`
3. `node scripts/verify-app.js`
4. `node scripts/verify-record-recovery.js`
5. `node scripts/verify-split.js`
6. `node scripts/verify-parity.js` (17 capabilities on both platforms)
7. `node scripts/verify-merge.js`
8. `node scripts/verify-api.js`
9. `make account-backend-verify`

### Verify `ios` steps

1. Select Xcode 16.4
2. `node ios/generate-xcodeproj.js`
3. `xcodebuild build` for generic iOS Simulator, `CODE_SIGNING_ALLOWED=NO`
4. `swift test` (`CurlPlanCoreTests`)
5. `xcodebuild test` `-only-testing:CurlPlanTests` (Store + Merge) on the first available iPhone Simulator

CI iOS builds are unsigned. They do not archive, sign with team `43DPAZ2867`, or talk to App Store Connect.

### Screenflow notes

- Required journey tests: `testDemoTabsDetailsAndRelaunch` on standard and small iPhones, `testOnboardingHomeClubAndSeasonMap` on the standard iPhone, and the small-iPhone journey again at `accessibility-medium` content size.
- Accessibility audits (`CurlPlanAccessibilityUITests`) are `continue-on-error: true`. A green screenflow conclusion does not mean those audits passed.
- Screenshot jobs write artifacts named `curlplan-screenshots-iphone-6.9` and `curlplan-screenshots-ipad-13` (14-day retention). They are not committed to the repo.
- Do not dispatch this workflow from a docs-only change. Q-017 exists specifically to avoid unnecessary hosted macOS minutes.

Record:

- CI workflow URL and conclusion:
- Deployment workflow URL and conclusion:
- Live URL and smoke-test timestamp:
- Rollback commit or artifact: known-good iOS source SHA for a forward rebuild; previous `main` SHA for the GitHub Pages preview

---

## Screenshot requirements

Capture path: `ios/CurlPlanUITests/CurlPlanScreenshotUITests.swift` (`testCaptureGallery`), driven by `.github/workflows/ios-screenflow-audit.yml`, checked by `scripts/check-ios-screenshots.py`.

Store gallery (`scripts/check-ios-screenshots.py` `STORE`), written under `app-store/iphone-6.9/` and `app-store/ipad-13/`:

1. `01-passport.png`
2. `02-locker-room.png`
3. `03-stop-detail.png`
4. `04-curler-profile.png`
5. `05-spiels.png`
6. `06-roster.png`
7. `07-compose.png`

Review gallery (`REVIEW`), iPhone only (`captureReview: true`), both `review/light-ice/` and `review/dark-arena/`:

1. `01-demo-gate.png`
2. `02-passport.png`
3. `03-locker-room.png`
4. `04-spiels.png`
5. `05-roster.png`
6. `06-stop-detail.png`
7. `07-curler-profile.png`
8. `08-message-thread.png`
9. `09-compose.png`
10. `10-settings.png`

Count: 7 iPhone store + 7 iPad store + 10 light-ice review + 10 dark-arena review = **34 PNGs**. That matches Q-017.

Pixel sizes enforced by the workflow:

| Device class | Preferred Simulator names | Size |
| --- | --- | --- |
| iPhone 6.9" | iPhone 16 Pro Max or iPhone 16 Plus | 1320×2868 or 1290×2796 |
| iPad 13" | iPad Pro 13-inch (M4) or (M5), with or without parentheses | 2064×2752 |

Each PNG must match the exact width and height and be at least 50,000 bytes. Screenshots must stay fake/anonymous: demo season only (`--screenshot-season`), no personal or family details.

App Store Connect also needs the 1024×1024 marketing icon from `AppIcon-1024.png`. Confirm the archive contains the compiled asset catalog before upload (`CHANGELOG.md` 2026-10-04: a previous upload was rejected for missing 120×120 iPhone icon, 152×152 iPad icon, and `CFBundleIconName`).

---

## Evidence recorded 2026-12-22

This section distinguishes what CI has already proven from what still needs a Mac, a Simulator on Mickey, or Dave.

### Confirmed in repository files

- Bundle ID `com.davehomeassist.CurlPlan`, team `43DPAZ2867`, version `1.0` (4), automatic signing, iOS 17.0, iPhone + iPad.
- Account backend URL, ATS exception, and `curlplan` URL scheme as quoted above.
- Privacy manifest and app icon catalog are in the generated Resources phase.
- `PrivacyInfo.xcprivacy` declares no tracking.
- Web preview and Classic URLs are live.
- Support and privacy policy URLs are absent (404).

### Local Linux verification on this checklist revision

These commands were run on 2026-12-22 from the repository root while preparing this document. They do not replace Mac / Simulator proof.

| Command | Result |
| --- | --- |
| `node scripts/gen-seed.js --check` | generated files are up to date |
| `node scripts/verify-app.js` | ok (root `index.html` + `sw.js`) |
| `node scripts/verify-parity.js` | all 17 capabilities present on both platforms |
| `node scripts/verify-split.js` | ok (`classic/`) |
| `node scripts/verify-record-recovery.js` | passed |
| `node scripts/verify-merge.js` | 14 pair fixtures + 1 associativity regression passed |
| `node scripts/verify-api.js` | sync handler OK |
| `make account-backend-verify` | 24/24 PASS |
| `make feature-review` | docs-only; claim scan PASS |

### CI green on `main`

| Check | Commit | Result | URL |
| --- | --- | --- | --- |
| Verify `web` + `ios` | `60e798c` | success (2026-12-22T10:17:16Z). `swift test` 54/54. `CurlPlanTests` 30/30. Simulator: iPhone 16 Pro. Xcode 16.4. `** BUILD SUCCEEDED **` / `** TEST SUCCEEDED **` | https://github.com/DaveHomeAssist/curl-plan/actions/runs/51031007732 |
| Security baseline | `60e798c` | success | https://github.com/DaveHomeAssist/curl-plan/actions/runs/51031007754 |

`main` Verify does **not** run `CurlPlanJourneyUITests`, screenshot capture, or accessibility audits.

### CI green on pull-request heads, not on `main`

These runs prove the named PR branches. They are not evidence that current `main` contains those UI fixes.

| PR | Head | Screenflow / screenshots | URL |
| --- | --- | --- | --- |
| #32 club share payload | `10565c5` | Screenflow success; iPhone 6.9" and iPad 13" screenshot jobs success (2026-12-22) | https://github.com/DaveHomeAssist/curl-plan/actions/runs/51022831044 |
| #31 settings / profile / sign-out | `b694832` | Reported 6/6 CI green in `QUEUE.md` | see PR #31 checks |
| #30 Passport stats polish | `36a4f3c` | Reported 6/6 CI green in `QUEUE.md` | see PR #30 checks |
| #29 one review per club | `25795f7` | Reported 6/6 CI green in `QUEUE.md` | see PR #29 checks |

QUEUE notes for those PRs also cite higher `swift test` / `CurlPlanTests` counts on the PR heads (for example 60/60 and 31/31 on #32). Current `main` CI evidence remains 54/54 Core and 30/30 Simulator unit tests on `60e798c`.

### Historical Simulator / device evidence (not current `main`)

- `docs/curlplan-ui-screenflow-evidence-2026-06-26.md`: CurlPlan Audit iPhone 17, iOS 26.5, older `CurlPlanPrimaryScreenflowUITests` pass. `CLAUDE.md` states that current-revision, physical-device, and untested interactive flows need their own evidence.
- `docs/reviews/curlplan-journey-audit-2026-09-23.md`: web, Classic, native CI, and a later iPad launch. VoiceOver was still required. Contrast findings remained on that revision.
- `docs/curlplan-ios-audit-gap-report-2026-12-05.md`: hands-on Simulator audit of `main` at `28b4f02`. Several P0/P1 items were later addressed in code on `main` or in open PRs; remaining Phase 3 queue items are listed above. The report itself says physical device, VoiceOver, large Dynamic Type, landscape, and iPad were not covered.

### Still requires a local Mac / Xcode Simulator (Mickey) or Dave

- Full `CurlPlanJourneyUITests` on the release SHA, including accounts-off if that is the ship configuration.
- `CurlPlanAccessibilityUITests` plus a real VoiceOver pass.
- Dynamic Type visual check (Q-003 is blocked on Mickey headroom).
- Archive, distribution signing, and built-Info.plist inspection.
- Screenshot visual audit against the release UI (Q-017).
- Public HTTPS account backend **or** accounts disabled for review (Q-021).
- Support URL, privacy policy URL, listing copy (Q-016).
- Encryption / privacy questionnaire answers.
- TestFlight upload and App Store submission.

### Known risks and explicitly deferred proof

- Account sync in the shipping plist depends on a tailnet HTTP host.
- CI does not execute the journey UI suite on `main` pushes.
- Accessibility CI jobs are allowed to fail without failing the screenflow workflow.
- `ios/README.md` still contains older "runtime unproven / never launched" wording; later audits did launch the app. Prefer the dated audit receipts over that README paragraph, and still require current-revision proof.
- Open Phase 3 PRs are not release evidence for `main` until they merge and `Verify` is green on the merge commit.
- GitHub Pages deploys the web preview on every `main` push. That is not an App Store release.
- App Store recovery rebuilds the known-good source as a new version. Apple requires a new submission; store users stay on the live version until that update is approved ([Create a new version](https://developer.apple.com/help/app-store-connect/update-your-app/create-a-new-version/)). Increment `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`, then have Dave submit the rebuilt version for review. If an update cannot be submitted, Apple's remaining option is to remove the app from sale. Record the known-good source SHA at submission time so that rebuild has a named starting point.
- Rollback for the web preview is the previous `main` SHA on GitHub Pages. Record that SHA at submission time.

---

## Release-day field block

Copy this block into the release notes or PR and fill it for the candidate commit.

- Product and version: CurlPlan iOS 1.0 (`CURRENT_PROJECT_VERSION` ____)
- Release owner: Dave
- Source branch: `main`
- Commit SHA:
- User-facing artifact: signed archive, bundle ID `com.davehomeassist.CurlPlan`, team `43DPAZ2867`, App Store Connect app ID `6784026151`
- Schema or migration version: `curlplan-ios` v1; season `schemaVersion` 3; Classic `SCHEMA_VERSION` 4
- Inputs and source timestamps: `data/season-seed.json`, `data/curling-clubs.json`
- Test, lint, and build commands: see [Local verification](#local-verification)
- Accessibility proof: keyboard, VoiceOver, 200% zoom, contrast, target size, reduced motion
- Security proof: `Security baseline` workflow plus archive configuration review
- CI workflow URL and conclusion:
- Deployment workflow URL and conclusion: GitHub Pages (web preview only)
- Live URL and smoke-test timestamp: https://davehomeassist.github.io/curl-plan/
- Rollback commit or artifact: known-good iOS source SHA for a forward rebuild; previous `main` SHA for the GitHub Pages preview
- Known risks and explicitly deferred proof: see [Pre-submission blockers](#pre-submission-blockers)
- Public contact: `avbydave@gmail.com`
- Support URL:
- Privacy policy URL:
- Accounts in this build: public HTTPS backend / disabled for review (circle one)
- Dave submission timestamp:
