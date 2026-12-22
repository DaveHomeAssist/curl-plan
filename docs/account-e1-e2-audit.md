# CurlPlan E1 + E2 account foundation audit

Date: 2026-12-22  
Audited revision: `main` at `a2f65c1abe05301657892ec2a0632949f23138f3`  
Scope: Q-020 written pass/gap matrix. Local fixtures only. No live accounts, no tailnet host, no `Info.plist` or hosting change.  
Criteria sources: E1/E2 "done when" in the CurlPlan v2 roadmap, Phase 1 and Phase 2 tables in [curlplan-accounts-social-roadmap-2026-06-28.md](curlplan-accounts-social-roadmap-2026-06-28.md), and the Dec 5 local-first account decision in `CLAUDE.md`.

## Verdict

E1 and E2 are **not accepted** on `main` today.

Local fixtures prove a handle-and-password account backend, session revoke, export, deletion, second-session season restore, and a three-way `SeasonMerge` used by `AccountSync`. They do not prove the in-app screenflow, public HTTPS reachability, sign-out that keeps the season on the device, user-facing conflict resolution, or copy that matches roster contact sync.

| Gate | Result |
| --- | --- |
| E1 Account Foundation | **GAP** (fixture contract mostly present; product acceptance incomplete) |
| E2 Cloud Sync Without Social | **GAP** (merge and version check exist; conflict UI, tombstone filter, profile merge, and idempotent mutation IDs do not) |
| Production / TestFlight account claims | **BLOCKED** by Q-021 |

Ratings used below: **PASS**, **PARTIAL**, **GAP**, **BLOCKED**.

## Evidence planes

Keep these separate. A pass on one plane is not a pass on another.

| Plane | What this audit used | What it can prove |
| --- | --- | --- |
| Linux / local fixtures (this VM) | `make account-backend-verify`, `node scripts/verify-merge.js`, `node scripts/verify-api.js`, `node scripts/verify-record-recovery.js`, `node scripts/verify-parity.js`, `make feature-review`, source inspection | Backend HTTP contract on `127.0.0.1`, CRDT algebra, web recovery, token parity |
| macOS CI on `main` (supporting, not re-run here) | Last green Verify `ios` job on `ad06a27` ([run 51035467188](https://github.com/DaveHomeAssist/curl-plan/actions/runs/51035467188)): SwiftPM **54/54**, `CurlPlanTests` **30/30** | `AccountSyncTests` including `testTwoDevicesConvergeThroughTheServer` against `FakeSeasonServer` |
| iOS Simulator on Mickey | Not run. Simulator headroom is a standing queue hold | In-app create, sign-in, Settings, Keychain, export sheet, delete confirmation, Dynamic Type |
| Q-021 | `Info.plist` still points at tailnet HTTP `http://dominic.tailae148c.ts.net:8787` | Public HTTPS, or accounts-off, required before non-tailnet devices or App Review |

`scripts/verify-account-remote.mjs` was **not** run. It targets the live development host.

## Commands run on this audit

Working tree: `main` / `a2f65c1`. Host: Ubuntu 24.04 Linux. No external account host was contacted.

| Command | Result | Counts |
| --- | --- | --- |
| `node scripts/verify-merge.js` | PASS, exit 0 | 17 checks printed; summary `14 pair fixtures + 1 associativity regressions all pass` |
| `node scripts/verify-api.js` | PASS, exit 0 | 13/13 handler checks |
| `node scripts/verify-record-recovery.js` | PASS, exit 0 | one success line: draft reload, correction, rating, ownership, safe deletion, merge, validation, storage failure, account isolation, dialog focus |
| `node scripts/verify-parity.js` | PASS, exit 0 | 17/17 capabilities, including `iOS accounts (handle + password, local-first sync)` |
| `make account-backend-verify` | PASS, exit 0 | 24/24 `PASS` lines |
| `make feature-review` | PASS, exit 0 | no changed files on `main`; claim scan PASS |
| `swift test --scratch-path /tmp/curlplan-spm-build` | FAIL, exit 1 | 0 tests executed. Swift 6.2.4 Linux toolchain installed for the attempt. Compile stopped: `AccountRuntime.swift:1` `no such module 'Combine'` (`SeasonSync.swift` also imports Combine; `AccountRuntime.swift` imports Security) |

`Package.swift` declares `platforms: [.macOS(.v14)]`. CurlPlanCore is an Apple-platform package. Linux cannot execute `swift test` for this repo.

Supporting CI counts above are from the last successful `main` Verify before this audit's queue-only commits. App sources on `a2f65c1` match that tree.

## Unmerged work that does not change this `main` audit

Audit `main` as it stands. These items are noted only so later merges are not mistaken for current proof.

| Item | State | Effect on E1/E2 if merged |
| --- | --- | --- |
| [PR #31](https://github.com/DaveHomeAssist/curl-plan/pull/31) Settings profile edit / sign-out confirmation | Open, unmerged | Adds sign-out confirmation, post-onboarding profile edit, and three-way **profile** merge in `SeasonSync.swift`. Does **not** stop `AccountSync.signOut()` from calling `forgetAccountCache` after a clean sync. Confirmation copy still says the season stays in the account. |
| Local `1404448` (`fix/account-ui-test-bugs`) | Not on GitHub (`gh` 422). Queue lists it as a Mickey-only tree | Cannot inspect. Queue notes prior accounts-off UI journeys. Not part of `main`. |
| [PR #29](https://github.com/DaveHomeAssist/curl-plan/pull/29)–[#32](https://github.com/DaveHomeAssist/curl-plan/pull/32), [#33](https://github.com/DaveHomeAssist/curl-plan/pull/33), [#34](https://github.com/DaveHomeAssist/curl-plan/pull/34) | Open, unmerged | Outside E1/E2 except as later UI context |

## E1 Account Foundation

E1 done when: account A can create data, sign out, sign in on another device, see the same season, delete the account, and no local-only screen claims cloud truth unless it came from the backend. Roadmap Phase 1 also requires export, server session labeling, and claim control.

### E1 matrix

| ID | Criterion | Rating | Evidence on `main` | Remaining proof |
| --- | --- | --- | --- | --- |
| E1-01 | Account creation (handle + password, no email) | **PARTIAL** | `AccountRuntime.createAccount` posts handle, display name, home club, password, then signs in and imports the season (`AccountRuntime.swift:251-276`). Onboarding `AuthView.createAccount` (`AuthView.swift:103-121`). Settings `saveToAccount` (`AccountViews.swift:301-307`). Backend rejects weak passwords (`verify-account-backend` AS 01). `AccountRuntimeTests.testRuntimeCreatesSignsOutAndRestoresSeasonWithoutPersistingBearerSession`. | In-app create screenflow on Simulator. Public host (Q-021). |
| E1-02 | Sign in issues a server session; UI labels it server-backed | **PARTIAL** | Backend AS 01 sign-in. `AccountRuntime.signIn` (`AccountRuntime.swift:279-306`). Settings shows `@handle` and `SYNCED ACCOUNT` (`SettingsSheet.swift:103-104`, `AccountViews.swift:235-243`). Passport eyebrow `Your season` when `backendAccountID != nil` (`PassportView.swift:119`). | Simulator proof that a signed-in session is labeled from the account API, including Release/Debug with backend off. |
| E1-03 | Sign out revokes the server session; account-only views become signed out | **PARTIAL** | `AccountRuntime.signOut` posts `/v1/auth/sign-out` and clears the vault (`AccountRuntime.swift:353-371`). Backend AS 01: signed-out token gets `SESSION_INVALID`. `AccountSync.signOut` then `store.signOut()` (`SeasonSync.swift:147-163`). | Simulator Settings path. `main` has no sign-out confirmation (`SettingsSheet.swift:58-70`, `AccountViews.swift:253-260`). Dec 5 audit gap #8. PR #31 adds confirmation, still unmerged. |
| E1-04 | Sign out leaves the season on the device | **GAP** | Local-first rule: season always lives on the device (`CLAUDE.md`; `AccountViews.swift:6`). After a clean sync, `AccountSync.signOut` calls `store.forgetAccountCache` and `clearBase`, and returns "this device no longer keeps a copy" (`SeasonSync.swift:147-163`, `Models.swift:1221-1228`). `AccountSyncTests.testTwoDevicesConvergeThroughTheServer` **asserts** the tablet cache is gone. Unsynced sign-out keeps the cache. Revoked-session path keeps records (`testARevokedSessionSignsTheDeviceOutButKeepsItsRecords`). Device-only and demo sign-out keep the local bucket (`Store.signOut`, `Models.swift:1174-1176`). | Product rule conflict: shared-device wipe vs local-first keep. Q-020 asks for data staying on device. |
| E1-05 | Cross-device sign-in restores the same season | **PARTIAL** | Backend AS 02 restores Dana's season on device B. `AccountRuntimeTests` restore. `AccountSyncTests.testTwoDevicesConvergeThroughTheServer` converges phone and tablet through `FakeSeasonServer`. `AccountFlows.signIn` enters the restored profile (`AccountViews.swift:161-173`). | Two-simulator or device UI proof. Non-tailnet devices cannot reach the `Info.plist` URL (Q-021). |
| E1-06 | Local JSON export | **PASS** (fixture / unit) | Settings Backup → Export writes `Store.backupData()` (`SettingsSheet.swift:154-171`, `Models.swift:1263-1267`). `RosterContactTests` round-trips roster details through backup. Journey UI covers "Backup exported." (`CurlPlanJourneyUITests.swift:676`) on Simulator historically; not re-run here. | Current-revision Simulator export on Mickey if release evidence is required. |
| E1-07 | Account export includes profile, season, owned shared objects, audit-safe metadata | **PARTIAL** | `GET /v1/me/export` builds `accountExportDocument` with account, profile, season, owned objects, relationships, memberships, interactions, reports; credentials and sessions omitted (`server.mjs:201-206`, `813-832`). Verifier AS 01 download checks no passwords, hashes, salts, or bearer tokens. iOS `downloadAccountData` (`AccountRuntime.swift:329-350`) and Settings "Download my data" (`AccountViews.swift:252`, `310-319`). `AccountRuntimeTests` rejects mismatched account and unsupported format. | iOS export UI on Simulator. Shared-object rows are empty until E5 exists in the live app. |
| E1-08 | Account deletion revokes sessions and removes or anonymizes owned data | **PARTIAL** | `DELETE /v1/me` marks deleted, drops profile/season/credentials, revokes sessions, removes owned objects (`server.mjs:221-249`). AS 03: future sign-in fails; deletion survives restart. iOS `deleteAccount` (`AccountRuntime.swift:374-392`) and Settings confirmation that the phone keeps a device-only copy (`AccountViews.swift:212-217`, `322-338`). | Simulator delete screenflow. Password recovery is still absent (roadmap: deferred, needs email). |
| E1-09 | Error and offline handling | **PARTIAL** | Credential errors mapped in `AccountHandle.message` (`AccountViews.swift:34-41`): taken handle, bad credentials, weak password, network, rate limit. HTTP failures become `NETWORK_UNAVAILABLE` (`AccountHTTPBackend.swift:303-308`). `AccountSync` maps 401 / `ACCOUNT_DELETED` to signed out, network to `.offline`, other API errors to `.failed` (`SeasonSync.swift:173-182`). Settings shows offline and failed copy (`AccountViews.swift:224-247`). Backend rate-limits credential attempts (verifier last PASS). | Simulator offline/error UI. No password-reset path. |
| E1-10 | Claim control: no local-only screen claims cloud restore without an account API response | **PARTIAL** | Unconfigured runtime sends zero requests (`AccountRuntimeTests.testUnconfiguredRuntimeDoesNotSendAccountRequests`). `resolveBackendURL` honors `CURLPLAN_ACCOUNT_BACKEND_URL=off` (`AccountRuntime.swift:223-248`). Device-only copy: "Nothing leaves this phone" (`AuthView.swift:432-433`). | Shipped `Info.plist` still configures the tailnet URL, so a default build is account-configured. UI journeys on `main` do not set accounts off in the shared scheme (`CurlPlan.xcscheme`). |
| E1-11 | Privacy and copy alignment | **GAP** | Onboarding: "A handle and a password. No email." and "Handle and password only. No email, no contacts." (`AuthView.swift:317`, `432`). Account sheet comment: no email collected (`AccountViews.swift:6`). Roster still collects `Contact details` with placeholder "Phone or email (private)" (`RosterView.swift:139`). Those values live on `Curler.rosterDetails.contact` (`Models.swift:20-22`, `58`) inside `AppState.addedCurlers`, and `seasonPayload()` uploads full `state` (`Models.swift:1192-1195`). Account backup therefore carries roster phone/email notes. | Align copy with what sync uploads, or keep contacts off the account document. |

### E1 notes

- Web preview stays credential-free (`verify-parity` onboarding tokens). E1/E2 acceptance is an iOS + `services/account-backend` question.
- `FR-ACCOUNT` in the feature-review matrix is still Yellow and still names the July tailnet remote verifier. This audit did not refresh that matrix (docs-only, `main` as-is).
- Roadmap "Last verified: 2026-07-11" said Release/Archive were unconfigured. Current `Info.plist:15-16` sets `CurlPlanAccountBackendURL` for the merged plist, not a Debug-only override.

## E2 Cloud Sync Without Social

E2 done when: local edits, offline edits, relaunch, second-device restore, failed sync, and conflict resolution all have tested user-facing states. Phase 2 also requires versioned changes, an offline queue, conflict receipts, reducer tests, and Settings diagnostics for last synced, pending, failed, and conflicted.

Live iOS sync is `AccountSync` + `SeasonMerge` in `SeasonSync.swift`, writing `POST /v1/me/season/changes` with `baseVersion`. The older CRDT (`Merge.swift`, `src/merge.js`, `api/src/handler.js`) is a separate algebra. `verify-merge.js` and `verify-api.js` prove that CRDT path. They do **not** execute `SeasonMerge`.

### E2 matrix

| ID | Criterion | Rating | Evidence on `main` | Remaining proof |
| --- | --- | --- | --- | --- |
| E2-01 | Three-way `SeasonSync.swift` merge (base, device, server) | **PARTIAL** | `SeasonMerge.merge(base:local:remote:)` (`SeasonSync.swift:13-40`). Unchanged side takes the other; both changed: this device wins (`SeasonSync.swift:42-46`). `AccountSync.syncOnce` loads `cp.sync.base:<accountID>`, merges, pushes (`SeasonSync.swift:191-214`). Tests: `testMergeKeepsBothSidesAdditionsAndPropagatesDeletesAndEdits`, `testMergeFromEmptyBaseIsAUnion`, `testTwoDevicesConvergeThroughTheServer`. | Profile is **not** in `SeasonMerge` on `main`. `syncOnce` copies `store.seasonPayload()` and only replaces `next.state`, so this device's profile overwrites the server profile. PR #31 adds `SeasonMerge.profile`; unmerged. |
| E2-02 | Local edits sync; device B receives the same state | **PARTIAL** | Fake two-device test converges kelowna / vernon / calgary visits. Backend AS 04 advances server version. | Simulator two-device or device+fixture UI. Public host (Q-021). |
| E2-03 | Offline edits queue, label pending, sync after reconnect | **PARTIAL** | Season stays in `UserDefaults`. `AccountSync` treats offline as normal (`SeasonSync.swift:94-96`, `176-178`). Settings: "OFFLINE · CHANGES WAIT ON THIS PHONE" and "Changes made offline go up the next time you're online." (`AccountViews.swift:229`, `248`). There is no durable `OfflineSeasonMutation` queue in `AccountSync`. `AccountSocialContractTests.testOfflineQueueRoundTripsPendingMutationAcrossRelaunch` only round-trips the contract struct. | User-facing **pending** state distinct from offline. Simulator reconnect proof. |
| E2-04 | Pending and synced states survive relaunch | **PARTIAL** | Saved Keychain-style session reopens (`AccountRuntime.restoreSavedSession`, `AccountSyncTests.testSavedSessionReopensAfterRelaunchAndSignOutForgetsIt`). Sync base persists in defaults (`SeasonSync.swift:221-228`). `AccountSync.start` syncs on launch (`SeasonSync.swift:122-133`). | Simulator relaunch with accounts on. Linux cannot exercise Keychain. |
| E2-05 | Failed sync is retryable and does not lose local work | **PARTIAL** | `.failed(String)` keeps `store.state`. Settings shows the reason and "Sync now" (`AccountViews.swift:243-247`). Revoked session keeps visits (`AccountSyncTests.testARevokedSessionSignsTheDeviceOutButKeepsItsRecords`). | Simulator failure UI. No dedicated offline/failure `AccountSyncTests` beyond revoke. |
| E2-06 | Conflict resolution: stale version yields a receipt; user can keep local, keep server, or merge where safe | **GAP** | Backend returns `VERSION_CONFLICT` (AS 05; `server.mjs:295-296`). Client retries fetch/merge/write up to 3 times, then throws (`SeasonSync.swift:191-218`). Merge is automatic; both-changed records keep **this device**. No conflict receipt UI, no keep-local / keep-server choice. Settings has no `CONFLICTED` status (`AccountViews.swift:224-232`: idle, syncing, synced, offline, failed, signedOut). | Meets neither the E2 done-when nor Phase 2 "keep local, keep server, or merge where safe". |
| E2-07 | Tombstones / deletes | **PARTIAL** | Store writes tombstones on delete (`Models.swift` review/post/curler/spiel paths). `SeasonMerge` unions tombstone maps with later `deletedAt` winning (`SeasonSync.swift:33-38`). List merge drops a record missing on the winning side (`SeasonSync.swift:58-67`). `testMergeKeepsBothSidesAdditionsAndPropagatesDeletesAndEdits` deletes `gone` on the phone and expects it absent. `SeasonMerge` does **not** apply the v4 rule "drop item if tombstone `deletedAt >= item.at`" (`Merge.swift:9-12`, [curlplan-tombstone-design-2026-08-21.md](curlplan-tombstone-design-2026-08-21.md)). A stale replica that still holds the item can keep it when both sides differ from base, because local wins and the merged tombstone is stored beside the live item. | Fixture for concurrent edit vs delete on `SeasonMerge`. Wire tombstone filtering or document a different delete rule. |
| E2-08 | Idempotency | **PARTIAL** | `SeasonMerge` second pass is idempotent in `testMergeKeepsBothSidesAdditionsAndPropagatesDeletesAndEdits`. CRDT `verify-merge.js` idempotency passes for the other algebra. Backend stores `clientMutationID` on the receipt (`server.mjs:293-313`) and does not look up a prior ID. `AccountRuntime.pushSeason` mints a new `ios-` UUID every write (`AccountRuntime.swift:204-209`). A retried POST after a lost 200 is a new mutation; safety depends on version check plus re-merge, not mutation-id replay. | Persist and reuse `clientMutationID`; reject or replay duplicates. |
| E2-09 | Recovery edge cases | **PARTIAL** | Foreign season rejected (`SEASON_ACCOUNT_MISMATCH`, `AccountRuntimeTests.testSignInRejectsSeasonOwnedByAnotherAccount`). Export account mismatch rejected. Invalid remote payload rejected (`AccountStoreTests.testRemotePayloadRejectsFieldsThatTolerantLocalDecoderWouldDrop`). Delete keeps a device-only copy. Clean sign-out **removes** the account cache (E1-04). `verify-record-recovery.js` covers web drafts, not iOS account sync. | Simulator recovery: restore JSON, delete account, sign out, relaunch offline. |
| E2-10 | UI distinguishes local, pending, failed, conflicted, and synced | **GAP** | Settings distinguishes synced account vs this phone vs demo (`SettingsSheet.swift:103-104`) and sync line states listed in E2-06. No pending or conflicted labels. Passport does not show sync diagnostics. | Phase 2 Settings diagnostics row is unmet. |
| E2-11 | `clientMutationID` / versioned change log | **PARTIAL** | Backend requires `baseVersion`, `clientMutationID`, `domains` and returns a receipt (AS 04). iOS sends all `SeasonDomain` cases on every push (`AccountRuntime.swift:206-208`). | Domain-level receipts are not shown in UI. |

### E2 notes

- `FR-SYNC` in the feature-review matrix still says "Red until implemented". `SeasonSync.swift` is on `main`, so that rating is stale, but E2 done-when is still unmet.
- `verify-api.js` exercises `api/src/handler.js` (in-memory D1 stub). That is not the Node account backend the iOS app calls.
- `AccountSeasonPayload.validated` requires `schemaVersion == 3` (`AccountSocialContracts.swift:59`). The backend verifier fixture uses `schemaVersion: 4` (`verify-account-backend.mjs:458`). Live iOS import uses the Swift encoder default of 3. Keep those contracts from drifting.

## What is proven vs still required

### Proven on Linux / local fixtures

- Account backend create, weak/wrong password, sign-in, import, export sections, sign-out revoke, device-B restore, version bump, stale conflict envelope, delete, restart persistence, rate limit: **24/24**.
- CRDT merge laws and tombstone fixtures: **verify-merge** pass.
- Legacy sync Worker handler: **verify-api** 13/13.
- Web record recovery and 17/17 parity tokens, including iOS account symbols.

### Requires iOS Simulator on Mickey

- Onboarding create / sign-in with accounts configured.
- Settings sign-out, download, delete confirmation, offline banner.
- Keychain session restore after relaunch.
- Local JSON export/import sheets.
- Two-simulator restore (AS 01 / AS 02 UI proof named in the roadmap).
- Current `CurlPlanJourneyUITests` with an explicit accounts-off launch. The shared scheme does not set `CURLPLAN_ACCOUNT_BACKEND_URL=off`.

### Blocked by Q-021

- Any non-tailnet phone using the `Info.plist` HTTP URL.
- Public TLS, production rate-limit posture, and App Review reachability.
- Decision still open: public HTTPS host, or accounts-off in `Info.plist` for the initial build.
- This audit did not change `Info.plist`, hosting, or live accounts.

## Acceptance call

Do not mark E1 or E2 done.

Minimum follow-ups before a later acceptance pass, without expanding into E3–E7:

1. Decide sign-out retention: keep the season on device (Q-020 / local-first) or keep the current shared-device cache wipe, and make copy match.
2. Align "No email, no contacts" with roster `contact` sync, or stop uploading contacts.
3. Add user-facing conflict handling, or formally narrow E2 done-when.
4. Merge profile with the same three-way rule as season records (PR #31 is the open candidate).
5. Filter or otherwise settle tombstone deletes inside `SeasonMerge`.
6. Prove in-app AS 01–03 on Simulator, then resolve Q-021 before any production account claim.
