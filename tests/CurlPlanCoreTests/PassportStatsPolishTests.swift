import XCTest
@testable import CurlPlanCore

// Audit #6: Passport win dash, single-club headline, US miles, city subtitles.
final class PassportStatsPolishTests: XCTestCase {
    private let suite = "curlplan.passport.polish.tests"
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

    func testZeroGamesShowsDashAndEarlySeasonHeadline() {
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Vice", exp: "Veteran",
                                             clubId: "eau-claire-curling-club"))
        XCTAssertEqual(store.derivedStats().games, 0)
        XCTAssertEqual(store.derivedStats().win, 0)
        XCTAssertEqual(store.passportWinLabel(), "—")
        XCTAssertEqual(store.passportHeadlineAccent(), "this season")
    }

    func testSingleClubDropsCoastToCoastAndTwoClubsRestoreIt() {
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Skip", exp: "A few years",
                                             clubId: "eau-claire-curling-club"))
        store.addVisit("eau-claire-curling-club", date: "2026-12-05", note: "")
        XCTAssertEqual(store.derivedStats().clubs, 1)
        XCTAssertEqual(store.passportHeadlineAccent(), "first club")
        store.addVisit("duluth-curling-club", date: "2026-12-12", note: "")
        XCTAssertEqual(store.derivedStats().clubs, 2)
        XCTAssertEqual(store.passportHeadlineAccent(), "coast to coast")
        store.addResult(body: "", scoreFor: 8, scoreAgainst: 3, vs: "North")
        store.addResult(body: "", scoreFor: 2, scoreAgainst: 6, vs: "South")
        XCTAssertEqual(store.passportWinLabel(), "50%")
    }

    func testUSHomeClubUsesMilesWhileDemoKeepsKilometres() throws {
        let local = Store()
        local.startLocalSeason(DeviceProfile(name: "Pat", role: "Lead", exp: "Veteran",
                                             clubId: "eau-claire-curling-club"))
        XCTAssertTrue(local.usesMiles(locale: Locale(identifier: "fr_CA")))
        local.addVisit("duluth-curling-club", date: "2026-12-12", note: "")
        let usStats = local.seasonMapStats(local.mapStops())
        XCTAssertEqual(usStats.distanceLabel, "MI")
        XCTAssertFalse(usStats.km.isEmpty)

        let demo = Store()
        demo.exploreDemo()
        XCTAssertFalse(demo.usesMiles(locale: Locale(identifier: "en_US")))
        let demoStats = demo.seasonMapStats(demo.mapStops())
        XCTAssertEqual(demoStats.distanceLabel, "KM")
        XCTAssertTrue(demoStats.km.hasSuffix("k"), "Winnipeg to Kamloops stays over 1,000 km")
        XCTAssertEqual(demoStats.regionLabel, "PROV")
    }

    func testVisitAndStopSheetSubtitlesPreferCityOverClubName() throws {
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Skip", exp: "Veteran",
                                             clubId: "eau-claire-curling-club"))
        let home = try XCTUnwrap(store.homeStop())
        XCTAssertEqual(home.city, "Eau Claire")
        XCTAssertEqual(Store.stopVisitSubtitle(home), "WI · Eau Claire")
        XCTAssertEqual(Store.stopSheetPlace(home), "EAU CLAIRE, WI")
        XCTAssertFalse(Store.stopVisitSubtitle(home).localizedCaseInsensitiveContains("Curling Club"))

        store.exploreDemo()
        let kelowna = try XCTUnwrap(store.stop("kelowna"))
        XCTAssertTrue(kelowna.city.isEmpty)
        XCTAssertEqual(Store.stopVisitSubtitle(kelowna), "BC · Kelowna Curling Club")
        XCTAssertEqual(Store.stopSheetPlace(kelowna), "KELOWNA CURLING CLUB · JAN 9–11")
    }

    func testLocaleFallbackUsesMilesWhenNoHomeClubIsSet() {
        XCTAssertTrue(Store.localeUsesMiles(Locale(identifier: "en_US")))
        XCTAssertFalse(Store.localeUsesMiles(Locale(identifier: "en_CA")))
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Skip", exp: "First season", clubId: nil))
        XCTAssertNil(store.homeStop())
        XCTAssertTrue(store.usesMiles(locale: Locale(identifier: "en_US")))
        XCTAssertFalse(store.usesMiles(locale: Locale(identifier: "en_CA")))
        store.addVisit("eau-claire-curling-club", date: "2026-12-05", note: "")
        XCTAssertFalse(store.usesMiles(locale: Locale(identifier: "en_CA")),
                       "A Canadian-locale season with no home club stays on kilometres after a US visit")
        XCTAssertTrue(store.usesMiles(locale: Locale(identifier: "en_US")))
    }
}
