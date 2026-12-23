#!/usr/bin/env node
/* ============================================================
 * verify-parity.js — cross-platform capability gate.
 *
 * Asserts that each parity capability is present on BOTH the web app (index.html)
 * and the iOS port (ios/CurlPlan/*.swift). A capability that exists on one platform
 * but not the other fails CI — the tripwire that stops the two apps drifting again.
 *
 * This is a lightweight token checklist, not a behavioral test. Keep it honest:
 * when you add a capability to one side, add its token here and to the other side.
 * ============================================================ */
"use strict";
const fs = require("fs");
const path = require("path");

const root = path.resolve(__dirname, "..");
const web = fs.readFileSync(path.join(root, "index.html"), "utf8");
const iosDir = path.join(root, "ios", "CurlPlan");
const ios = fs.readdirSync(iosDir)
  .filter(f => f.endsWith(".swift"))
  .map(f => fs.readFileSync(path.join(iosDir, f), "utf8"))
  .join("\n");

// Each capability: tokens that must appear in the web corpus AND the iOS corpus.
const CAPABILITIES = [
  { name: "Shared seed source of truth",     web: ["SEED:START", "CLUBS:START"],            ios: ["enum Seed", "enum Clubs"] },
  { name: "No unbacked social actions", webAbsent: ["function toggleLike(", 'data-action="like"', "function postActions("], iosAbsent: ["store.toggleLike(", "PostActions(post:"] },
  { name: "Compose note/result/review",       web: ["openCompose(", 'type === "review"'],    ios: ["ComposeSheet", "func addNote(", "func addReview(", "func addResult("] },
  { name: "Messaging threads",                web: ["openThread(", "function sendMessage("], ios: ["MessageThreadView", "func sendMessage("] },
  { name: "Stop contributions",               web: ["submitVisit", "submitIceRead", "submitReview"], ios: ["func addVisit(", "func addIceRead(", "func addStopReview("] },
  { name: "Spiel registration unified (spielId)", web: ["spielById(p.spielId)"],             ios: ["spielId", "func spielStatus("] },
  { name: "Credential-free demo gate",        web: ["Demo only.", 'data-action="auth-demo"'], ios: ["Demo only.", "func exploreDemo("] },
  { name: "Personalized Passport / derived stats", web: ["function derivedStats(", "function visitedStops("], ios: ["func derivedStats(", "func visitedStops("] },
  { name: "Passport stats polish (win dash, headline, miles, city)", web: ["function passportWinLabel(", "function passportHeadlineAccent(", "function usesMiles(", "function stopVisitSubtitle(", "function stopSheetPlace("], ios: ["func passportWinLabel(", "func passportHeadlineAccent(", "func usesMiles(", "func stopVisitSubtitle(", "func stopSheetPlace("] },
  { name: "Functional search (Locker+Roster)", web: ["function lockerPosts(", "function rosterRows("], ios: ["func postMatches(", "SearchField"] },
  { name: "Create spiel / curler",            web: ["function submitNewSpiel(", "function submitNewCurler("], ios: ["func addSpiel(", "func addCurler(", "NewSpielSheet", "NewCurlerSheet"] },
  { name: "Following / Discover filter",       web: ["lockerTab", 'data-action="locker-tab"'], ios: ["lockerTab", "enum LockerTab"] },
  { name: "Onboarding (device-only profile)",  web: ["function obWelcome(", "function obHome(", "function obStart(", "function obLook(", "function obDone(", "function cleanProfile("],
    ios: ["OnboardingWelcome", "OnboardingDone", "func startLocalSeason(", "struct DeviceProfile", "func restoreOnboardingBackup("],
    // Onboarding never asks for an email. iOS accounts (2026-12-05) take a handle and a
    // password only; the web preview stays credential-free until it gets the same sync.
    webAbsent: ['type="password"', 'type="email"'], iosAbsent: [".emailAddress", "keyboardType(.email"] },
  { name: "iOS accounts (handle + password, local-first sync)", web: [],
    ios: ["final class AccountSync", "enum SeasonMerge", "final class KeychainSessionVault", "struct AccountCredentialSheet", "func moveLocalSeason("] },
  { name: "Generated club directory",         web: ["var CLUB_DIRECTORY", "function searchClubs("], ios: ["static let directory: [DirectoryClub]", "static func search("] },
  { name: "Season map (filters, route, stop sheet)", web: ["function viewMap(", "function mapStopVisible(", "function mapRouteSVG(", "function mapStopSheet(", "function mapStops("],
    ios: ["struct SeasonMapView", "enum Filter", "enum RouteMode", "func stopSheet(", "func mapStops("] },
  { name: "Demo totals match the map, demo badge", web: ["function passportStats(", "function demoBadge("], ios: ["func passportStats(", "struct DemoBadge"] },
  { name: "Season map empty states and filtered route", web: ["function mapEmptyMessage(", 'data-action="map-reset"'], ios: ["static func emptyMessage(", "curlplan.map.empty.reset"] },
  { name: "Club page tabs + club follow",     web: ["function clubTabs(", '"community"', "function isFollowingClub(", "function clubReviews("],
    ios: ["enum ClubTab", "case overview, ice, community", "func isFollowingClub(", "func clubReviews("] },
  { name: "Club share payload + web fallback", web: ["function clubSharePayload(", "function clubShareURL(", "Share club link"],
    ios: ["enum ClubShare", "SharePreview", "Share club link"] },
  { name: "Demo state scoping",               web: ["storeKey(", "curlplan-hifi-state-v1"],  ios: ["stateKey", "cp.state.v2"] },
  { name: "Settings profile edit and sign-out confirmation",
    web: ["function updateProfile(", "function confirmSignOut(", "Your local season data remains on this device.", "<h2>Settings</h2>"],
    ios: ["func updateProfile(", "Your local season data remains on this device.", "Text(\"Settings\")"] },
];

let failed = 0;
for (const cap of CAPABILITIES) {
  const missWeb = (cap.web || []).filter(t => !web.includes(t));
  const missIos = (cap.ios || []).filter(t => !ios.includes(t));
  const forbiddenWeb = (cap.webAbsent || []).filter(t => web.includes(t));
  const forbiddenIos = (cap.iosAbsent || []).filter(t => ios.includes(t));
  if (missWeb.length || missIos.length || forbiddenWeb.length || forbiddenIos.length) {
    failed++;
    console.error(`✗ ${cap.name}`);
    if (missWeb.length) console.error(`    web missing:  ${missWeb.join(", ")}`);
    if (missIos.length) console.error(`    iOS missing:  ${missIos.join(", ")}`);
    if (forbiddenWeb.length) console.error(`    web forbidden:  ${forbiddenWeb.join(", ")}`);
    if (forbiddenIos.length) console.error(`    iOS forbidden:  ${forbiddenIos.join(", ")}`);
  } else {
    console.log(`✓ ${cap.name}`);
  }
}

if (failed) {
  console.error(`\nverify-parity: ${failed} capability/capabilities out of parity.`);
  process.exit(1);
}
console.log(`\nverify-parity: all ${CAPABILITIES.length} capabilities present on both platforms ✓`);
