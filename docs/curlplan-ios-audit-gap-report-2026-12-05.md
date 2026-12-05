# CurlPlan iOS: hands-on audit gap report (2026-12-05)

This audit was done by hand in the simulator, not by reading code alone. Each finding is something that was seen and then traced to the code.

- **Build:** `main` at 28b4f02.
- **Device:** unsigned Debug build on the iPhone 18 Pro simulator (iOS 27.2), Xcode 27.2.
- **Test user:** a sample profile, "Pat Lee": Vice, Veteran, home ice Eau Claire CC, Arena theme, blue accent.

## Paths exercised

- Onboarding, all six steps: name, position, home club, start mode, look, done.
- Edges: back button, "No home club yet", sign out and re-enter (prefill), Explore the demo.
- Local season:
  - Passport and the mini map.
  - Club page, Overview / The Ice / Community: follow, Log visit, Add ice read, write / edit / delete a review, Directions, Share.
- Full season map: search, every filter chip, route toggle, zoom, locate, pin → stop sheet → Open club / ✕, Timeline.
- Locker, Spiels and Roster tabs in a local season.
- Settings: theme, accent, account row, Backup → Export (saved to Files), Sign out.
- Kill and relaunch to check persistence.
- Demo season: passport, map, filters.

## Severity key

| Level | Meaning |
|---|---|
| **P0** | Breaks the core loop or shows false data as real. Fix before anyone outside the team sees it. |
| **P1** | Wrong, misleading or inconsistent behaviour a user will notice. |
| **P2** | Polish: layout, copy, affordances. |

## Summary

| # | Sev | Area | Gap |
|---|---|---|---|
| 1 | P0 | Map / club discovery | No way to reach any club except home ice and the demo samples. The 162-club directory exists only inside onboarding. |
| 2 | P0 | Locker, Spiels, Roster, Passport | Demo people and events show in a fresh local season as if they were the user's own circle. |
| 3 | P0 | Onboarding / storage | "Start clean" isn't clean. It reopens the previous local season on this device. |
| 4 | P1 | Log visit | The date is free text, defaults to the literal "Today" and is saved verbatim. |
| 5 | P1 | Reviews | One user can stack unlimited reviews of the same club. A one-tap empty 5★ review saves. |
| 6 | P1 | Passport stats | "PROV" is hard-coded for a US season. "0%" WIN shows with 0 games. "coast to coast" shows with 1 club. |
| 7 | P1 | Demo | The demo passport contradicts its own map, and demo data isn't "marked as demo everywhere" as promised. |
| 8 | P1 | Settings | The profile can't be edited after onboarding. Sign out has no confirmation. |
| 9 | P1 | Share | Shares a bare `curlplan://` link with no title. It's dead for anyone without the app. |
| 10 | P1 | Season map | Filters and search give no zero-result feedback. The route ignores filters. The demo fit hides a pin under the controls. |
| 11 | P2 | Onboarding visuals | The Skip card has no pips, a stray half-circle sits on the club hero, the stamp label overlaps its ring, and the done screen has a large gap. |
| 12 | P2 | Club hero | The hog line strikes through the club name, and the house graphic sits under the status bar and buttons. |
| 13 | P2 | Sheets and forms | "Discard draft" shows on empty forms. The note box only takes taps on its first line. Curl keyboard and layout problems. |
| 14 | P2 | Copy and labels | "Ded.", repeated club names, "Undated" over dated cards, review byline wrap, and more. |

## P0

### 1. A local user can't reach any club except home ice

**Seen:**

- The full map's search placeholder is "Search clubs & cities".
- Typing "Duluth" dims the home pin and shows nothing: no results and no "no match" message.
- Duluth Curling Club is in the directory (`Clubs.generated.swift:232`).
- If you choose "No home club yet" in onboarding, the only club pages you can reach are the demo samples and clubs you already visited. There is nowhere to log a first real visit.

**Why:**

- `SeasonMapView.visible()` (`SeasonMapView.swift:33-47`) filters only `store.mapStops()`.
- `ClubDirectory` is used only by onboarding (`AuthView.swift`), the passport home-ice row and the club page facts.
- `Store.stop(_:)` can already resolve directory clubs (`Models.swift:528`), but no UI routes to them.

**Fix:**

- Let map search fall through to `ClubDirectory`, showing result rows that open the club page (where Log visit, Follow and Review already work).
- Add a "Find a club" entry on the passport.
- Give the "No home club yet" passport a call to action pointing to it.

### 2. Demo social data shows as the user's own circle

**Seen in a fresh "Start clean" local season, with no one followed:**

- **Locker → Following:** "5 curlers you follow are headed to *Brier Patch Open*", with Mark going locally, plus a Jo Mara club review.
- **Spiels:** Brier Patch Open, Okanagan Classic and Prairie Cashspiel, each with "N of your circle going".
- **Roster:** "YOUR CIRCLE · 5 CURLERS". Jo Mara and Erik Lindqvist are already "Following".
- **Passport:** a "Sample clubs and games" section with Kelowna Bonspiel 1–1 and demo people. The empty state says "open a sample club".
- The follow, the review and the visit Pat actually saved don't show in Locker.

**Why:** `Models.swift:523-525` always merges the seed data:

```swift
var curlers: [Curler] { state.addedCurlers + Seed.curlers }
var spiels:  [Spiel]  { state.addedSpiels  + Seed.spiels }
var allPosts: [Post]  { state.posts + Seed.feed }
```

The seed follow flags (`Curler.following`, `Models.swift:51`) are a baseline for every session. This breaks the project rule that unknown data is omitted, not faked.

**Fix:**

- Use `Seed.*` only when `auth.session == "demo"`.
- Give a local season honest empty states, such as "Follow curlers you meet" and "Add your first event".
- Feed Locker from the user's own actions: follows, reviews, visits.
- Drop the sample section from the local passport, or move it behind an explicit "Browse sample season" link.

### 3. "Start clean" reopens the previous season

**Steps:**

1. Log a visit, a review and an ice read as Pat.
2. Settings → Sign out. There is no confirmation.
3. Tap Start my season. The form is prefilled and starts at step 2.
4. Choose "No home club yet", then "Start clean".

**Seen:**

- The start-mode card promises "An empty season… 0 STOPS · 0 GAMES".
- The done screen says 0 CLUBS.
- The passport then opens with 1 club, 1 visit and all the old records.
- The same happens if a different person sets up on the same device: they inherit the first person's records.

**Why:**

- `startLocalSeason` → `setSession(Store.localSession)` (`Models.swift:569-574`, `1157-1160`) reloads the single `cp.state.v2:local` bucket.
- `signOut()` (`Models.swift:1127`) keeps it on disk.
- The welcome screen gives no "Resume Pat's season" cue.

**Fix:**

- When a local bucket exists, offer two clear choices: *Resume Pat Lee's season* (with counts) and *Start fresh*.
- Start fresh should move the old bucket to `recoveryBackup`, which already exists, before clearing it.
- Make the copy on the step 4 card and the done screen match what actually loads.

## P1

### 4. The Log visit date is free text and saves "Today" verbatim

**Seen:**

- The Date field defaults to the literal string "Today" (`Models.swift:348`, `StopDetailView.swift:748`).
- History shows "Visit · Today" now and will still say "Today" next month.
- Ice reads use a DatePicker and ISO dates ("2026-12-05"), so the two records are inconsistent.

**Fix:** use a `DatePicker` defaulting to now, store ISO 8601, and render relative or short dates.

### 5. Reviews can be stacked and saved empty

**Seen:**

- After posting a 4★ review, "Write a review" is still there and opens a blank form.
- Saving it with no text, at the default 5★, added a second review: "2 REVIEWS", average 4.0.
- The review placeholder ("Great ice, friendly club, fast bar service.") is nearly the same contrast as real text.

**What works:** edit (prefilled, re-rates) and delete (with confirmation).

**Why:** `saveReview` (`Models.swift:1022`) inserts a new entry whenever `editingID == nil`, with no check for an existing review by the same user and no check for an empty note.

**Fix:**

- One review per user per club: change "Write a review" to "Edit your review" once one exists.
- Require either a star tap or text.
- Dim the placeholder.

### 6. Passport stats and headline are wrong for a new US season

**Seen:**

- The passport shows "1 PROV" for a Wisconsin season. The full map correctly says "STATES" (`regionLabel`, `Models.swift:654`), but the passport hard-codes `"PROV"` (`PassportView.swift:108`, `:118`).
- "0% WIN" shows with 0 games. It should be "—".
- The headline "On the ice, *coast to coast*" shows with one club.
- The map and stop sheet use KM for a US user.
- The visits row subtitle repeats the club name ("WI · Eau Claire Curling Club"), as does the map stop sheet. It should show the city.

### 7. The demo contradicts itself and isn't marked as demo

**Seen on the demo passport:**

- The stats show 0 CLUBS / 0 PROV / 0 GAMES and "0 VISIT LOCATIONS LOGGED".
- The same demo's map says 5 CLUBS / 3 PROV / 1.7k KM / 5 MET, and the sample section shows Kelowna 1–1.
- The eyebrow reads "YOUR DEVICE LOG".

**The promise:** onboarding's "Try the demo" card says "Marked as demo everywhere". In practice only the map's "SAMPLE SEASON" and Settings' "DEMO SESSION" say so.

**Fix:**

- Use one source for demo totals.
- Add a persistent DEMO badge in the passport header and on the Locker, Spiels and Roster titles.

### 8. Settings: no profile editing, and sign out has no confirmation

- Name, position, experience and home club can be changed only by signing out and redoing onboarding.
- Sign out acts at once, with no confirmation and no note that the data stays on the device.
- The sheet is titled "Appearance" but holds the account row.
- The Classic note says "native demo records" to a local user.

### 9. Share sends a bare `curlplan://` link

**Seen:** after a ~2 s delay, the share sheet shows `curlplan://stop/eau-claire-curling-club` with a blank placeholder icon, no club name, and "Open in Safari" as an option.

**Why:** `ShareLink(item: Route.stop(stopID).url)` (`StopDetailView.swift:153`).

**Effect:** a recipient without the app gets a dead link.

**Fix:**

- Share a web URL that opens the club in the web app (this needs a web route if there isn't one), or share text plus a URL with the club name and city.
- Add a `SharePreview` with a title and icon.

### 10. Season map: filters and search give no feedback

**Seen:**

- The Wins and People filters, and a no-match search, only dim the pins. There is no "No wins logged yet" or "No clubs match 'Duluth'" message.
- The summary stats don't change with the filter.
- In the demo, the dotted route line stays drawn through dimmed stops.
- The demo's first fit puts the easternmost pin under the zoom controls.
- "Timeline ›" just opens the first stop's sheet. With one stop there is no timeline to step through.

**What works:**

- Pin → stop sheet → Open club and ✕.
- Route toggle (Travel order ↔ From home).
- Zoom ±, and locate (which fits to the stops).

**Fix:**

- Add a small empty-state pill under the chips.
- Filter the route polyline with `visible`.
- Pad the fit by the overlay insets.

## P2: polish

### 11. Onboarding visuals

- **Step 2:** the Skip position card has a blank top because its data has `pips: 0` (`AuthView.swift:111-116`). The other cards show pips. The web uses `.ob-pos .pips`.
- **Step 3:** a stray white half-circle sits at the bottom-left of the selected club card's hero.
- **Step 6:** the stamp label (e.g. "EAU CLAIRE · WI") overlaps the dashed ring. There is also a large empty gap between the hero and the headline.
- **Welcome, returning user:** says "Setup takes about a minute" with no resume cue (see #3).

### 12. Club hero

- The decorative red hog line runs through the club name like a strikethrough.
- The house graphic sits under the status bar and behind the heart, directions and share buttons, so those buttons have low contrast.

### 13. Sheets and forms

- **Log visit and review sheets:**
  - "Discard draft" shows in red on a fresh, untouched form.
- **Note text areas** (`CPTextArea`, `Components.swift:460-485`):
  - Only the first line accepts taps; the rest of the 74 pt box is dead.
  - Fix: make the whole box focus the field with `.contentShape` plus `@FocusState`.
- **Ice read sheet:**
  - The Curl field is half-hidden behind the Close / Save bar.
  - Curl (ft) uses the alphabet keyboard; it should be `.decimalPad`.
  - After saving, the Speed cell is taller than its neighbours because the date wraps, so the three cells misalign.
- **The Ice tab:**
  - The primary button is Log visit, not Add ice read.
- **Backup sheet:**
  - Uses stock grouped iOS styling, unlike the rest of the app.
- **Delays:**
  - The file exporter and the share sheet take about 2 s to appear, with no pressed or loading state, so the first tap looks dead.

### 14. Copy and labels

- **The Ice tab:** ice type is abbreviated to "Ded." (`StopDetailView.swift:475`). It should read "Dedicated".
- **Review card:** the byline wraps as "DEC 2026 · ON / THIS DEVICE".
- **Spiels:** the section header "Undated events and samples" sits over cards that have dates. Those dates also have no year.
- **Mini passport map:** a dotted grid with no basemap, so pins float without geography. This is acceptable as decoration but reads as unfinished.

## Verified working

- **Onboarding:** all six steps; the back button keeps state; re-entry prefills; Arena theme and blue accent apply live; the look-preview clip fix holds.
- **Directory search in onboarding:** "wisconsin" returns 17 of 162.
- **Follow club:** the heart fills and the label changes to "Following club".
- **Log visit:** VISITS = 1 and the passport shows 1 club / 1 visit.
- **Ice read:** saves, and shows as Keen / 4 ft / 1 YOUR READ.
- **Reviews:** create, edit (prefilled) and delete (with confirmation); the average updates.
- **Directions:** hands off to Apple Maps, with a "◀ CurlPlan" return.
- **Getting there:** the map and address render.
- **Backup → Export:** saves "CurlPlan iOS Backup" to Files and confirms "Backup exported."
- **Relaunch:** kill and relaunch keeps the local session, records and theme.

## Not covered

- Physical device, VoiceOver, Dynamic Type at large sizes, landscape and iPad.
- Light "Ice" theme (only a spot check).
- Restore from a file (the picker wasn't driven) and the backend-account path.
- The Classic web link.
- Offline map tiles.

## Suggested order

1. **#2 then #3:** stop showing false data and stop silently reusing records. Both are small, contained Store changes.
2. **#1:** directory-backed club search and open. This unlocks the core "map every club you play" loop.
3. **#4 and #5:** fix the data shapes (ISO dates, one review per user) before more data accumulates on devices.
4. **#6–#10**, then the P2 sweep. Add a UI test per P0/P1 to `CurlPlanJourneyUITests`.
