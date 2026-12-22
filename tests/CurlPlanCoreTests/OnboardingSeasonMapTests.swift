import XCTest
@testable import CurlPlanCore

// Onboarding device profile, the generated club directory, the season map and the
// club page's derived data — the native side of the web ob*/viewMap/viewStop work.
final class OnboardingSeasonMapTests: XCTestCase {
    private let suite = "curlplan.onboarding.tests"
    private var previous: UserDefaults!

    override func setUp() {
        super.setUp()
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        previous = Store.defaults
        Store.defaults = defaults
    }

    override func tearDown() {
        Store.defaults.removePersistentDomain(forName: suite)
        Store.defaults = previous
        super.tearDown()
    }

    // MARK: Directory

    func testDirectoryIsGeocodedAndSearchable() throws {
        XCTAssertEqual(ClubDirectory.all.count, 162, "Only geocoded clubs from data/curling-clubs.json")
        XCTAssertEqual(Set(ClubDirectory.all.map(\.id)).count, ClubDirectory.all.count, "Club IDs are unique")
        for c in ClubDirectory.all {
            XCTAssertTrue((-90...90).contains(c.lat) && (-180...180).contains(c.lng), c.id)
            XCTAssertFalse(c.name.isEmpty || c.city.isEmpty || c.state.isEmpty, c.id)
        }
        let rocket = try XCTUnwrap(ClubDirectory.club("rocket-city-curling-club"))
        XCTAssertEqual(rocket.city, "Huntsville")
        XCTAssertEqual(rocket.sheets, 5)
        XCTAssertEqual(rocket.yearFounded, 2018)
        XCTAssertEqual(ClubDirectory.stateAbbr(rocket.state), "AL")

        XCTAssertTrue(ClubDirectory.search("").isEmpty)
        XCTAssertTrue(ClubDirectory.search("huntsville").contains { $0.id == rocket.id })
        XCTAssertTrue(ClubDirectory.search("rocket AL").contains { $0.id == rocket.id }, "Every term must match; state codes count")
        XCTAssertTrue(ClubDirectory.search("rocket zzz").isEmpty)
        XCTAssertEqual(ClubDirectory.code("Jersey Pinelands Curling Club"), "JP", "Matches web clubCode: curling/club are skipped")
        XCTAssertEqual(ClubDirectory.code("Rocket City Curling Club"), "RC")
        XCTAssertEqual(ClubDirectory.shortName("Kamloops Curling Club"), "Kamloops")
        XCTAssertEqual(ClubDirectory.shortName("Kamloops CC"), "Kamloops")
    }

    func testDirectoryClubsResolveAsStops() throws {
        let store = Store()
        let stop = try XCTUnwrap(store.stop("rocket-city-curling-club"))
        XCTAssertNotNil(stop.dir)
        XCTAssertEqual(stop.prov, "AL")
        XCTAssertEqual(stop.record, "—")
        XCTAssertTrue(stop.games.isEmpty && stop.met.isEmpty, "Directory clubs carry no invented games or people")
        XCTAssertNotNil(store.stop("kelowna"), "Seed stops still resolve first")
        XCTAssertNil(store.stop("not-a-club"))
    }

    func testSeedStopsCarryCoordinates() {
        for s in Seed.stops {
            XCTAssertTrue((40...60).contains(s.lat) && (-130 ... -90).contains(s.lng), "\(s.id) has lat/lng from the seed")
        }
    }

    // MARK: Device profile + local session

    func testProfileCleaningMatchesWeb() throws {
        XCTAssertNil(DeviceProfile.cleaned(name: "   ", role: "Skip", exp: "Veteran", clubId: nil))
        let p = try XCTUnwrap(DeviceProfile.cleaned(name: "  Dana   Mercer ", role: "Goalie", exp: "Forever", clubId: "nope"))
        XCTAssertEqual(p.name, "Dana Mercer")
        XCTAssertEqual(p.role, "Skip")
        XCTAssertEqual(p.exp, "A few years")
        XCTAssertNil(p.clubId, "Unknown club IDs are dropped")
        XCTAssertEqual(DeviceProfile.cleaned(name: String(repeating: "a", count: 80), role: "Lead", exp: "Veteran", clubId: nil)?.name.count, 60)
    }

    func testLocalSeasonIsDeviceOnlyAndSurvivesRelaunch() throws {
        let store = Store()
        XCTAssertFalse(store.isSignedIn)
        let profile = DeviceProfile(name: "Pat Lee", role: "Vice", exp: "First season", clubId: "rocket-city-curling-club")
        store.startLocalSeason(profile)
        XCTAssertTrue(store.isSignedIn)
        XCTAssertTrue(store.isRealAccount)
        XCTAssertTrue(store.isLocalSeason)
        let user = try XCTUnwrap(store.currentUser())
        XCTAssertEqual(user.id, "local")
        XCTAssertEqual(user.club, "Rocket City Curling Club")
        XCTAssertEqual(user.prov, "AL")
        XCTAssertEqual(store.me.initials, "PL")
        XCTAssertTrue(store.me.season.hasSuffix("· on this device"))

        let raw = String(data: try XCTUnwrap(Store.defaults.data(forKey: "cp.auth.v1")), encoding: .utf8) ?? ""
        for forbidden in ["email", "password", "passHash", "token"] {
            XCTAssertFalse(raw.lowercased().contains(forbidden.lowercased()), "Auth never stores \(forbidden)")
        }

        let reopened = Store()
        XCTAssertEqual(reopened.currentUser()?.id, "local", "A device season reopens on relaunch")
        XCTAssertEqual(reopened.deviceProfile?.name, "Pat Lee")

        reopened.signOut()
        XCTAssertFalse(reopened.isSignedIn)
        XCTAssertEqual(reopened.deviceProfile?.name, "Pat Lee", "Sign-out keeps the profile so setup can prefill it")
    }

    func testLocalSessionWithoutProfileIsDropped() {
        Store.defaults.set(Data(#"{"session":"local"}"#.utf8), forKey: "cp.auth.v1")
        XCTAssertFalse(Store().isSignedIn)
        Store.defaults.set(Data(#"{"session":"local","profile":{"name":" ","role":"Skip","exp":"Veteran"}}"#.utf8), forKey: "cp.auth.v1")
        XCTAssertFalse(Store().isSignedIn, "A blank profile name cannot open a season")
    }

    func testDemoAndLocalSeasonsKeepSeparateRecords() {
        let store = Store()
        store.exploreDemo()
        store.addVisit("kelowna", date: "2026-01-11", note: "demo")
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Lead", exp: "Veteran", clubId: nil))
        XCTAssertTrue(store.visits("kelowna").isEmpty, "The device season starts clean")
        store.signOut()
        store.exploreDemo()
        XCTAssertEqual(store.visits("kelowna").count, 1)
    }

    func testOnboardingRestoreChecksTheFile() throws {
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Lead", exp: "Veteran", clubId: nil))
        store.addVisit("kelowna", date: "2026-01-11", note: "kept")
        let backup = try store.backupData()
        store.signOut()

        XCTAssertThrowsError(try store.restoreOnboardingBackup(Data("{}".utf8), profile: nil))
        XCTAssertFalse(store.isSignedIn, "A rejected file leaves the device signed out")
        XCTAssertThrowsError(try store.restoreOnboardingBackup(backup, profile: nil), "A device season needs a name")
        XCTAssertFalse(store.isSignedIn)

        try store.restoreOnboardingBackup(backup, profile: DeviceProfile(name: "Pat", role: "Lead", exp: "Veteran", clubId: nil))
        XCTAssertTrue(store.isLocalSeason)
        XCTAssertEqual(store.visits("kelowna").first?.note, "kept")
    }

    // MARK: Season map

    func testSeasonLabelTurnsOverInAugust() {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 3
        let cal = Calendar(identifier: .gregorian)
        XCTAssertEqual(Store.seasonLabel(cal.date(from: c)!), "2026–27")
        c.month = 7
        XCTAssertEqual(Store.seasonLabel(cal.date(from: c)!), "2025–26")
    }

    func testDemoMapStopsRunInSeasonOrder() {
        let store = Store()
        store.exploreDemo()
        let ids = store.mapStops().map(\.id)
        XCTAssertEqual(ids, ["winnipeg", "calgary", "vernon", "kelowna", "kamloops"],
                       "Oct, Nov, Dec, Jan, then the undated sample stop")
        XCTAssertEqual(store.homeStop()?.id, "kamloops")
        let stats = store.seasonMapStats(store.mapStops())
        XCTAssertEqual(stats.clubs, 5)
        XCTAssertEqual(stats.regions, 3)
        XCTAssertEqual(stats.regionLabel, "PROV")
        XCTAssertEqual(stats.distanceLabel, "KM")
        XCTAssertTrue(stats.km.hasSuffix("k"), "Winnipeg to Kamloops is well over 1,000 km")
    }

    func testLocalMapStartsAtHomeThenVisitsInTravelOrder() {
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Skip", exp: "Veteran", clubId: "rocket-city-curling-club"))
        XCTAssertEqual(store.mapStops().map(\.id), ["rocket-city-curling-club"])
        store.addVisit("vernon", date: "2025-12-02", note: "")
        store.addVisit("winnipeg", date: "2025-10-26", note: "")
        XCTAssertEqual(store.mapStops().map(\.id), ["rocket-city-curling-club", "vernon", "winnipeg"],
                       "Home, then first-visit order")
        XCTAssertEqual(store.seasonMapStats(store.mapStops()).regionLabel, "STATES")
        XCTAssertEqual(store.seasonMapStats(store.mapStops()).distanceLabel, "MI")
    }

    func testRecordWins() throws {
        XCTAssertTrue(Store.recordWins(try XCTUnwrap(Seed.stops.first { $0.id == "winnipeg" })))
        XCTAssertFalse(Store.recordWins(try XCTUnwrap(Seed.stops.first { $0.id == "kelowna" })))
        XCTAssertFalse(Store.recordWins(try XCTUnwrap(Seed.stops.first { $0.id == "kamloops" })))
    }

    // MARK: Club page

    func testClubFollowAndReviews() throws {
        let store = Store()
        store.exploreDemo()
        let kelowna = try XCTUnwrap(store.stop("kelowna"))
        XCTAssertFalse(store.isFollowingClub("kelowna"))
        store.toggleFollowClub("kelowna")
        XCTAssertTrue(store.isFollowingClub("kelowna"))
        XCTAssertFalse(store.isFollowing("kelowna"), "Club follows do not leak into the curler graph")

        let before = store.clubReviews(kelowna).count
        XCTAssertFalse(store.saveReview("kelowna", draft: ReviewDraft()), "Empty untouched review stays unpublished")
        XCTAssertTrue(store.reviews("kelowna").isEmpty)
        store.addStopReview("kelowna", stars: 4, note: "Great ice")
        let reviews = store.clubReviews(kelowna)
        XCTAssertEqual(reviews.count, before + 1)
        XCTAssertNotNil(reviews.first?.local, "Your local review comes first")
        XCTAssertEqual(reviews.first?.stars, 4)

        XCTAssertTrue(store.saveReview("kelowna", draft: ReviewDraft(stars: 5, note: "Rewritten")))
        XCTAssertEqual(store.reviews("kelowna").count, 1, "One review per user per club")
        XCTAssertEqual(store.reviews("kelowna").first?.note, "Rewritten")
        XCTAssertEqual(store.clubReviews(kelowna).count, before + 1)
    }

    func testProfileEditPersistsAndLeavesSeasonRecordsAlone() throws {
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat Lee", role: "Vice", exp: "Veteran",
                                             clubId: "rocket-city-curling-club"))
        store.addVisit("rocket-city-curling-club", date: "2026-12-05", note: "League night")
        let records = store.state
        XCTAssertFalse(store.updateProfile(DeviceProfile(name: "", role: "Skip", exp: "Veteran", clubId: nil)))
        XCTAssertTrue(store.updateProfile(DeviceProfile(name: "Sam Ortiz", role: "Lead", exp: "First season",
                                                        clubId: "duluth-curling-club")))
        XCTAssertEqual(store.me.name, "Sam Ortiz")
        XCTAssertEqual(store.homeStop()?.id, "duluth-curling-club")
        XCTAssertEqual(store.state, records)
        let reopened = Store()
        XCTAssertEqual(reopened.deviceProfile?.name, "Sam Ortiz")
        XCTAssertEqual(reopened.visits("rocket-city-curling-club").first?.note, "League night")
        reopened.signOut()
        XCTAssertEqual(reopened.deviceProfile?.name, "Sam Ortiz")
        let resumed = Store()
        resumed.startLocalSeason(try XCTUnwrap(resumed.deviceProfile), fresh: false)
        XCTAssertEqual(resumed.visits("rocket-city-curling-club").count, 1, "Sign-out leaves the local season on the device")
    }
}
