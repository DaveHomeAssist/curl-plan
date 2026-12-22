# CurlPlan App Store listing draft

Review-ready App Store Connect metadata for CurlPlan iOS 1.0. Every feature claim below is grounded in the iOS sources on `main` as inspected for Q-016. This file is a draft for Dave to paste into App Store Connect. It does not submit, host, or change the app.

Public contact for every listing field: `avbydave@gmail.com`.

## How to read the limited fields

Paste only the text inside each fenced block. Character counts were measured in Python 3 with `len()` on that exact string (Unicode code points, no trailing newline). Apple’s limits:

| Field | Limit | Count | Status |
| --- | ---: | ---: | --- |
| App Name | 30 | 8 | Within limit |
| Subtitle | 30 | 24 | Within limit |
| Promotional Text | 170 | 150 | Within limit |
| Description | 4000 | 2531 | Within limit |
| Keywords | 100 | 96 | Within limit |
| What's New | 4000 | 319 | Within limit |

Keywords omit every word already used in App Name or Subtitle (`CurlPlan`, `Your`, `season`, `circle`).

---

## 1. App Name

```
CurlPlan
```

Count: 8 / 30.

Matches the in-app header (`PassportView`) and `PRODUCT_NAME` (`CurlPlan`). The App Store Connect record historically used the hyphenated form Curl-Plan; this draft uses the shipping product name.

## 2. Subtitle

```
Your season, your circle
```

Count: 24 / 30.

Matches the onboarding welcome headline in `AuthView`.

## 3. Promotional Text

```
Map clubs, log ice reads, track spiels, and keep your curling season on this phone. Try the demo with no account. Optional handle-and-password backup.
```

Count: 150 / 170.

Promotional Text can be updated without a new binary. Keep the optional-account clause only if the submitted build still offers accounts. If Q-021 disables accounts, replace this field with the accounts-off line in [Pre-submission blockers](#pre-submission-blockers).

## 4. Description

```
CurlPlan is a personal curling season log for people who already play. It keeps clubs, games, ice reads, and your circle on this iPhone or iPad.

PASSPORT
Passport is the home tab. It shows season totals from the visits and results you log, a mini season map, home ice, and recent clubs. Open Settings from the avatar to switch Ice or Arena theme, house accent, and pebble texture.

SEASON MAP AND CLUB DIRECTORY
Open the full-screen Season Map from Passport. Pins mark your stops. Filter by wins, people you met, or home ice. Join stops in travel order or from home. Search the club directory by name, city, or state. The directory ships 162 geocoded clubs. Open any club for Overview, The Ice, and Community. Log a visit, add an ice read, write a review, follow the club, open Directions in Maps, or share a club link.

SPIELS AND BONSPIELS
The Spiels tab is your season schedule. Add a league game, practice, bonspiel, or other event with a name, location, and end time after the start. Mark Going, Considering, or Not going. That mark is local attendance intent, not event registration. Overlap checks flag colliding events.

LOCKER ROOM
Locker Room is the local feed. Post a note, result, review, or practice log. Filter Following or Discover, and search the feed. Drafts stay on this device.

ICE READS
On a club page, The Ice tab records speed, curl in feet, sheet, date, and notes so you remember how that ice played.

ROSTER
Roster is your circle. Search, add a contact, open a profile, and follow or unfollow. A message thread stays on this device and is not delivered to another person.

DEMO SEASON
Explore the demo to walk a sample season of clubs, games, and a roster. Demo records stay marked as demo and stay separate from a season you start yourself.

LOCAL-FIRST STORAGE AND EXPORT
Start with This phone only, or Start clean when accounts are off. The season stays on the device and works offline. Settings, Backup and restore exports a private JSON file and can restore it later. Account signup does not ask for an email. A roster contact can store a phone or email you type; on this path that stays on the device.

When a public account backend is enabled for the submitted build, an optional account uses a handle and a password (no email) to back up the same season and keep another device in step. That backup includes roster contact names and any phone or email you typed. The season still lives on the phone. Account sync is optional. This phone only and the demo do not need it.

Requires iOS 17 or later.
```

Count: 2531 / 4000.

Do not add likes, comments, live chat delivery, GPS check-in, official results, public roster, or a Gear tab. Those are not shipping iOS surfaces. The archived Classic planner is a separate Safari page linked from welcome and Settings; it is not a native tab.

## 5. Keywords

```
curling,bonspiel,spiel,ice,club,passport,roster,locker,skip,sheet,pebble,draw,map,backup,offline
```

Count: 96 / 100.

Comma-separated, no spaces. Recheck after any App Name or Subtitle edit.

## 6. What's New (v1.0)

```
CurlPlan 1.0 is the first App Store release.

Keep a personal curling season on this iPhone or iPad: Passport, Season Map, a 162-club directory, Spiels, Locker Room, ice reads, and Roster. Try the demo with no account. Seasons started on this phone stay on the device, work offline, and export as a private JSON backup.
```

Count: 319 / 4000.

If the submitted build enables public account sync, append one sentence: `Optional handle-and-password accounts can back up the same season.` Do not mention accounts in What's New if Q-021 ships an accounts-off build.

## 7. Category, Age Rating, and Copyright

| Field | Recommendation | Why |
| --- | --- | --- |
| Primary category | Sports | Personal curling season log, club map, spiels, ice reads. |
| Secondary category | Lifestyle | Season notebook and circle roster, not a live score service. |
| Age rating | 4+ | No unrestricted web browser, no public social graph, no gambling, no mature themes. Local notes, reviews, and undelivered message drafts stay on device. Re-run Apple’s questionnaire at submit time. |
| Copyright | `2026 CurlPlan` | Brand-only line. Do not put a personal or family name on the public listing. |
| Price | Free | No in-app purchase or subscription ships in the iOS sources. |
| Bundle ID | `com.davehomeassist.CurlPlan` | `ios/generate-xcodeproj.js` and the Xcode project. |
| Version | `1.0` | `MARKETING_VERSION`. |
| Devices | iPhone and iPad | `TARGETED_DEVICE_FAMILY = "1,2"`. |
| Minimum OS | iOS 17.0 | Deployment target. |

## 8. URLs and Contact

| Field | Value | Live? |
| --- | --- | --- |
| Public contact | `avbydave@gmail.com` | Use this address only. |
| Marketing URL | https://davehomeassist.github.io/curl-plan/ | Live. GitHub Pages serves the web Hi-Fi preview. |
| Classic planner (in-app Safari link) | https://davehomeassist.github.io/curl-plan/classic/ | Live. Separate browser app; not native data sync. |
| Support URL | **TODO / pre-submission blocker.** No support page is published. `https://davehomeassist.github.io/curl-plan/support` and `.../support.html` return 404. | Missing |
| Privacy Policy URL | **TODO / pre-submission blocker.** No privacy policy page is published. `https://davehomeassist.github.io/curl-plan/privacy`, `.../privacy.html`, `.../privacy-policy`, and `.../privacy-policy.html` return 404. | Missing |

Apple requires a working Support URL and Privacy Policy URL before review. Do not paste the marketing URL into those fields and call them done. Publish dedicated pages, then replace the TODO rows. Until then, Support and Privacy Policy URLs are blockers.

`sitemap.xml` lists only the marketing URL.

## 9. App Privacy (Nutrition Label) Draft

Grounded in `ios/CurlPlan/*.swift`, `Info.plist`, and `PrivacyInfo.xcprivacy`. No analytics, crash reporter, advertising SDK, or App Tracking Transparency prompt ships. The privacy manifest currently declares no collected data types, no tracking, and no accessed-API reasons.

The submitted answers depend on Q-021. Fill **one** column, matching the binary Dave actually uploads.

### A. Accounts off, or Demo / This phone only

This is the local-only path: `CURLPLAN_ACCOUNT_BACKEND_URL=off`, or a build whose account backend is disabled. Welcome copy reads `SAVED ON THIS DEVICE · NO ACCOUNT NEEDED`.

| Question | Draft answer |
| --- | --- |
| Data collected | No. Season records, profile name, visits, ice reads, reviews, posts, roster contacts, and local message drafts stay in on-device storage (`UserDefaults`). They are not sent to the developer. |
| Tracking | No. |
| Location | No location permission. Season Map uses club coordinates from the bundled directory. Directions opens Apple Maps with the club address. The locate control centers on home ice or the season, not the device GPS. |
| Contact | Account signup collects no email. Optional roster “Phone or email (private)” stays in the local contact record and is not sent to the developer. |
| Account | None. |
| Export | User-initiated JSON backup via the system file exporter. The developer does not receive the file. |
| PrivacyInfo.xcprivacy | Current empty collected-data list matches this path. |

Recommended App Store Connect choice for this path: **Data Not Collected**.

### B. Optional account sync, only if a public HTTPS backend ships

This path exists in code today (`AccountViews`, `AccountRuntime`, `SeasonSync`, Keychain session vault) but Q-021 is still open. The current `Info.plist` backend URL is a private tailnet host, not a public App Review endpoint.

If Dave enables accounts for review:

| Data type | Collected? | Linked to identity? | Used for tracking? | Purpose |
| --- | --- | --- | --- | --- |
| User ID (handle) | Yes | Yes | No | App Functionality (account) |
| Name (profile name and roster contact names) | Yes | Yes | No | App Functionality (backup and sync) |
| Email Address | Yes, if a roster contact email is typed | Yes | No | App Functionality. Account signup itself asks for no email. |
| Phone Number | Yes, if a roster contact phone is typed | Yes | No | App Functionality |
| Contacts | Yes | Yes | No | App Functionality. User-entered roster list, not the system address book. |
| Other User Content (visits, ice reads, reviews, posts, events, local threads, drafts) | Yes | Yes | No | App Functionality (backup and sync) |
| Passwords | Used to authenticate; stored hashed on the account backend | Yes | No | App Functionality |
| Precise or coarse location | No | n/a | n/a | Not collected |
| Contacts from the system address book | No | n/a | n/a | Roster contacts are typed in-app |
| Diagnostics / analytics | No | n/a | n/a | None shipped |
| Tracking | No | n/a | n/a | No ATT prompt |

Account facts from code:

- Handle: 3 to 30 characters, letters, digits, dot, dash, underscore. Password minimum 8 characters.
- Bearer session lives in the Keychain, this device only, not iCloud Keychain.
- Season remains on device; sync is a three-way merge with a server version check.
- `Store.seasonPayload()` uploads the full `AppState`, including `addedCurlers` and `RosterDetails.contact`. `AccountSync.syncOnce()` does not strip phone or email.
- Settings offers Sync now, Download my data, Sign out, and Delete account. Delete removes the server account and season; the phone keeps a device-only copy.
- Offline edits wait on the phone and upload later.
- Onboarding currently says `Handle and password only. No email, no contacts.` That string is accurate for account signup and inaccurate if a synced season includes typed roster contact details. Fix that copy, or strip contact fields from the sync payload, before an accounts-on submission.

If this path ships, update `PrivacyInfo.xcprivacy` to match the nutrition label before upload. The current empty collected-data list would be inaccurate.

Do not declare public profiles, remote messaging, or a social graph. Follow, feed, and message threads are local to the season document. Message UI states that threads are saved on this device and not yet delivered.

## 10. App Review Notes Draft

```
CurlPlan 1.0 is a local-first curling season log. Account signup does not collect email.

FASTEST REVIEW PATH (no account, works offline after install)
1. Launch CurlPlan.
2. On the welcome screen, tap Explore the demo.
3. Passport: season totals, mini map, sample clubs. Tap the map to open Season Map. Search the club directory, tap a pin, open the club.
4. Club page: Overview, The Ice, Community. Log a visit or add an ice read.
5. Tabs: Locker (local feed), Spiels (schedule), Roster (circle).
6. Passport avatar opens Settings: Ice/Arena theme, Backup and restore (JSON export).
7. Sign out returns to welcome.

A personal season: Start my season, enter a name, pick a position, pick home ice or skip, choose This phone only or Start clean, then finish. Records stay on the device.

Message threads on a profile are local drafts. They are not delivered to another person. Going on a spiel is local attendance intent, not registration.

ACCOUNT / BACKEND (Q-021) — COMPLETE BEFORE SUBMIT
[PLACEHOLDER] Dave must choose one path and replace this block:
- Accounts-off: submitted build disables the account backend. Reviewers will not see Sign in or Start with an account. Season stays on device.
- Accounts-on: public HTTPS account backend is live. Demo account handle: [TODO]. Password: [TODO]. Reviewer can create a handle or use the demo account. Account signup asks for no email. If a roster contact includes a typed phone or email, that detail syncs with the season.
Do not submit while Info.plist still points at a private tailnet host that App Review cannot reach.

Support: avbydave@gmail.com
Support URL: [TODO — page not live]
Privacy Policy URL: [TODO — page not live]
```

## Pre-submission blockers

These are listing blockers, not work this draft performs.

1. **Support URL page is not live.** Publish a public support page, then paste that URL.
2. **Privacy Policy URL page is not live.** Publish a public privacy policy that matches the nutrition-label path in section 9, then paste that URL.
3. **Q-021 account backend hosting vs accounts-off.** Current `Info.plist` sets `CurlPlanAccountBackendURL` to a private tailnet HTTP host. App Review cannot use that host. Before submit, either host a public HTTPS backend or disable accounts in the submitted build. Update Promotional Text, Description, What's New, nutrition label, and review notes to match the chosen path.
4. **Accounts-off Promotional Text replacement** (use only if accounts are disabled):

```
Map clubs, log ice reads, track spiels, and keep your curling season on this phone. Try the demo with no account. Export a private backup anytime.
```

Count: 146 / 170.

5. **Privacy manifest vs accounts.** `PrivacyInfo.xcprivacy` currently declares no collected data. That matches accounts-off. If accounts ship, update the manifest and the nutrition label together, including roster names and any typed phone or email in the synced season.
6. **Accounts-on contact copy.** Onboarding says `No email, no contacts.` Roster can store a typed phone or email, and `seasonPayload()` uploads that field. Reconcile the string or the payload before an accounts-on submission.
7. **Do not paste personal or family names, personal email addresses, or private club and league details** into App Store Connect.

## Grounding notes (not for App Store Connect)

Inspected for this draft:

- Tabs: Passport, Locker, Spiels, Roster (`RootView`). Season Map opens from Passport (`PassportView`, `SeasonMapView`).
- Club directory: `ClubDirectory.all` is the geocoded subset of `data/curling-clubs.json`. Source file lists 166 clubs; 4 lack coordinates and are omitted from the iOS directory. Shipping search count is **162**.
- Ice reads: club page, The Ice tab (`StopDetailView`). Speed chips Keen / Fast / Medium / Slow, curl in feet, optional sheet and note.
- No iOS Gear tab or Gear screen. Ice reads are the shipping ice-condition surface. Classic Ice Notes and planner checklists live only in the Safari Classic app.
- Demo: `Store.exploreDemo()`, welcome control Explore the demo, Passport eyebrow Demo season. Seed sample: 5 stops, 5 curlers, 3 spiels, 3 feed items.
- Local backup: Settings, Backup and restore, `curlplan-ios` version 1 JSON, 5 MB cap (`SettingsSheet`, `Models.swift`).
- Onboarding start modes: account (only when backend configured), This phone only / Start clean, Try the demo, Restore a season (`AuthView`).
- Messages: `MessageThreadView` copy says local thread, saved on this device, not yet delivered.
- Roster contacts: `RosterView` accepts optional `Phone or email (private)` into `RosterDetails.contact`. Accounts-off keeps that on device. Accounts-on uploads it inside `seasonPayload()`.
- Likes: store helpers remain, but Locker cards do not show like or comment controls. Do not claim them.
- Live URL checks on 2026-12-22: marketing and Classic URLs returned content; support and privacy URLs returned 404.
- No existing `docs/` App Store listing file was present. Prior App Store handoff notes live outside this repo and were used only as context.

Q-016 deliverable: this draft. Dave reviews and pastes. This change does not edit `QUEUE.md`, `Info.plist`, app code, hosting, or App Store Connect.
