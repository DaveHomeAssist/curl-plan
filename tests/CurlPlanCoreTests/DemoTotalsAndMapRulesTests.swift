import XCTest
@testable import CurlPlanCore

// Audit #7: the demo Passport and map read the same totals.
// Audit #10: map filters give feedback, the route follows them, and the first fit clears the controls.
final class DemoTotalsAndMapRulesTests: XCTestCase {
    private let suite = "curlplan.demo.totals.tests"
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

    private func demo() -> Store { let s = Store(); s.exploreDemo(); return s }

    private func assertPassportMatchesMap(_ store: Store, _ note: String, line: UInt = #line) {
        let passport = store.passportStats(), map = store.seasonMapStats(store.mapStops())
        XCTAssertEqual(passport.clubs, map.clubs, note, line: line)
        XCTAssertEqual(passport.prov, map.regions, note, line: line)
    }

    // MARK: Demo totals

    func testDemoPassportShowsTheSampleSeasonTheMapShows() {
        let store = demo()
        let stats = store.passportStats()
        XCTAssertEqual(stats.clubs, 5)
        XCTAssertEqual(stats.prov, 3)
        XCTAssertEqual(stats.games, 8)
        XCTAssertEqual(stats.win, 63, "5 of the 8 sample games are wins")
        XCTAssertEqual(store.passportWinLabel(), "63%")
        XCTAssertEqual(store.passportHeadlineAccent(), "coast to coast")
        assertPassportMatchesMap(store, "Fresh demo")
        XCTAssertEqual(store.derivedStats().games, 0, "Samples are still not personal results")
    }

    func testDemoTotalsStayTogetherAsTheUserLogs() {
        let store = demo()
        store.addVisit("kelowna", date: "2026-01-11", note: "")
        XCTAssertEqual(store.passportStats().clubs, 5, "A visit to a sample club is not a second club")
        assertPassportMatchesMap(store, "Visit at a sample club")

        store.addVisit("duluth-curling-club", date: "2026-01-20", note: "")
        XCTAssertEqual(store.mapStops().last?.id, "duluth-curling-club", "A logged directory club joins the demo map")
        XCTAssertEqual(store.passportStats().clubs, 6)
        assertPassportMatchesMap(store, "Visit at a directory club")

        store.addResult(body: "", scoreFor: 8, scoreAgainst: 2, vs: "North")
        XCTAssertEqual(store.passportStats().games, 9)
        XCTAssertEqual(store.passportStats().win, 67)
    }

    func testScreenshotSeasonCountsEachGameOnce() {
        let store = demo()
        store.installScreenshotSeasonIfEmpty()
        XCTAssertEqual(store.derivedStats().games, 4)
        XCTAssertEqual(store.passportStats().games, 8, "The screenshot results restate sample games")
        assertPassportMatchesMap(store, "Screenshot season")
    }

    func testRealSeasonPassportCountsOnlyWhatWasLogged() {
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Skip", exp: "Veteran", clubId: "eau-claire-curling-club"))
        XCTAssertEqual(store.passportStats().clubs, 0)
        XCTAssertEqual(store.passportWinLabel(), "—")
        store.addVisit("duluth-curling-club", date: "2026-12-12", note: "")
        XCTAssertEqual(store.passportStats().clubs, store.derivedStats().clubs)
        XCTAssertEqual(store.passportStats().games, 0)
    }

    // MARK: Filters, route, feedback

    private func shown(_ store: Store, _ filter: SeasonMapRules.Filter, _ query: String = "") -> [Stop] {
        store.mapStops().filter { SeasonMapRules.matches($0, filter: filter, query: query, homeID: store.homeStop()?.id) }
    }

    func testFiltersAndSearchPickStops() {
        let store = demo()
        XCTAssertEqual(shown(store, .all).count, 5)
        XCTAssertEqual(shown(store, .wins).map(\.id), ["winnipeg"])
        XCTAssertEqual(shown(store, .people).map(\.id), ["winnipeg", "calgary", "vernon", "kelowna"])
        XCTAssertEqual(shown(store, .home).map(\.id), ["kamloops"])
        XCTAssertEqual(shown(store, .all, " bc  KELOWNA ").map(\.id), ["kelowna"])
        XCTAssertTrue(shown(store, .wins, "kelowna").isEmpty)
    }

    func testRouteJoinsOnlyShownStops() {
        let store = demo(), home = store.homeStop()
        func ids(_ filter: SeasonMapRules.Filter, _ mode: SeasonMapRules.RouteMode) -> [[String]] {
            SeasonMapRules.route(shown(store, filter), home: home, mode: mode).map { $0.map(\.id) }
        }
        XCTAssertEqual(ids(.all, .order), [["winnipeg", "calgary", "vernon", "kelowna", "kamloops"]])
        XCTAssertEqual(ids(.people, .order), [["winnipeg", "calgary", "vernon", "kelowna"]])
        XCTAssertEqual(ids(.wins, .order), [], "One stop has no route")
        XCTAssertEqual(ids(.wins, .home), [["kamloops", "winnipeg"]], "From home always starts at home ice")
        XCTAssertEqual(ids(.home, .home), [])
        XCTAssertEqual(ids(.all, .off), [])
        XCTAssertEqual(SeasonMapRules.route([], home: home, mode: .home).count, 0)
    }

    func testEmptyMessagesNameTheFilterAndTheSearch() {
        XCTAssertEqual(SeasonMapRules.emptyMessage(filter: .wins, query: " "), "No wins recorded at your clubs yet")
        XCTAssertEqual(SeasonMapRules.emptyMessage(filter: .people, query: ""), "No one met at your clubs yet")
        XCTAssertEqual(SeasonMapRules.emptyMessage(filter: .all, query: " zzz "), "No clubs match “zzz”")
        XCTAssertEqual(SeasonMapRules.emptyMessage(filter: .wins, query: "zzz"), "No clubs with wins match “zzz”")
        XCTAssertEqual(SeasonMapRules.emptyMessage(filter: .people, query: "zzz"), "No clubs with people you met match “zzz”")
        XCTAssertEqual(SeasonMapRules.emptyMessage(filter: .home, query: "zzz"), "Home ice does not match “zzz”")
    }

    // MARK: First fit

    /// Where a stop lands on screen once the map shows `frame` in a `width` × `height` view.
    private func point(_ s: Stop, _ f: SeasonMapRules.Frame, _ width: Double) -> (x: Double, y: Double) {
        let u = SeasonMapRules.unit(lat: s.lat, lng: s.lng), scale = width / f.width
        return ((u.x - f.x) * scale, (u.y - f.y) * scale)
    }

    func testFirstFitKeepsEveryPinInsideOneClearBand() throws {
        let stops = demo().mapStops(), w = 402.0, h = 874.0
        let beside = SeasonMapRules.Insets(top: 180, leading: 44, bottom: 270, trailing: 190)
        let above = SeasonMapRules.Insets(top: 180, leading: 44, bottom: 490, trailing: 44)
        let f = try XCTUnwrap(SeasonMapRules.fit(stops, width: w, height: h, bands: [beside, above]))
        XCTAssertEqual(f.width / f.height, w / h, accuracy: 0.0001, "The frame has the view's shape, so MapKit adds nothing")
        func inside(_ b: SeasonMapRules.Insets) -> Bool {
            stops.allSatisfy { s in
                let p = point(s, f, w)
                return p.x >= b.leading - 0.5 && p.x <= w - b.trailing + 0.5 && p.y >= b.top - 0.5 && p.y <= h - b.bottom + 0.5
            }
        }
        XCTAssertTrue(inside(beside) || inside(above))
        XCTAssertTrue(inside(above), "A wide season uses the full-width band above the controls")
    }

    /// With very large text the controls leave slivers that would push the season off screen.
    func testFirstFitSkipsSliversAndFallsBackToTheMapAboveTheSheet() throws {
        let stops = demo().mapStops(), w = 402.0, h = 874.0
        let sliver = SeasonMapRules.Insets(top: 204, leading: 44, bottom: 450, trailing: 330)
        let open = SeasonMapRules.Insets(top: 204, leading: 44, bottom: 540, trailing: 84)
        let sheetOnly = SeasonMapRules.Insets(top: 204, leading: 44, bottom: 450, trailing: 44)
        XCTAssertEqual(SeasonMapRules.fit(stops, width: w, height: h, bands: [sliver, open]),
                       SeasonMapRules.fit(stops, width: w, height: h, bands: [open]))
        XCTAssertNil(SeasonMapRules.fit(stops, width: w, height: h, bands: [sliver]))
        let f = try XCTUnwrap(SeasonMapRules.fit(stops, width: w, height: h, bands: [sliver], fallback: sheetOnly))
        for s in stops {
            let p = point(s, f, w)
            XCTAssertTrue(p.x >= 43.5 && p.x <= w - 43.5 && p.y >= 203.5 && p.y <= h - 449.5, "\(s.id) is on screen")
        }
    }

    func testFirstFitDoesNotZoomInOnASingleStop() throws {
        let store = Store()
        store.startLocalSeason(DeviceProfile(name: "Pat", role: "Skip", exp: "Veteran", clubId: "eau-claire-curling-club"))
        let band = SeasonMapRules.Insets(top: 180, leading: 44, bottom: 270, trailing: 44)
        let f = try XCTUnwrap(SeasonMapRules.fit(store.mapStops(), width: 402, height: 874, bands: [band]))
        XCTAssertEqual(f.width * 360, 4, accuracy: 0.001, "At least four degrees across")
        XCTAssertNil(SeasonMapRules.fit([], width: 402, height: 874, bands: [band]))
        XCTAssertNil(SeasonMapRules.fit(store.mapStops(), width: 0, height: 0, bands: [band]))
    }
}
