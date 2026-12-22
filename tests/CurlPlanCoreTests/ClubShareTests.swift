import XCTest
@testable import CurlPlanCore

final class ClubShareTests: XCTestCase {
    func testDirectoryClubIncludesNameCityRegionAndWebFallback() throws {
        let club = try XCTUnwrap(ClubDirectory.club("eau-claire-curling-club"))
        let payload = ClubShare.payload(for: ClubDirectory.stop(club))
        XCTAssertEqual(payload.clubName, "Eau Claire Curling Club")
        XCTAssertEqual(payload.city, "Eau Claire")
        XCTAssertEqual(payload.region, "WI")
        XCTAssertEqual(payload.cityLine, "Eau Claire, WI")
        XCTAssertEqual(payload.previewTitle, "Eau Claire Curling Club · Eau Claire, WI")
        XCTAssertEqual(payload.webURL.absoluteString, "https://davehomeassist.github.io/curl-plan/#stop/eau-claire-curling-club")
        XCTAssertTrue(payload.message.contains("Eau Claire Curling Club"))
        XCTAssertTrue(payload.message.contains("Eau Claire, WI"))
        XCTAssertTrue(payload.message.contains(payload.webURL.absoluteString))
        XCTAssertFalse(payload.webURL.absoluteString.contains("curlplan://"))
        XCTAssertEqual(payload.webURL.scheme, "https")
    }

    func testSampleStopWithoutCityFallsBackToRegion() throws {
        let stop = try XCTUnwrap(Seed.stops.first { $0.id == "kelowna" })
        XCTAssertTrue(stop.city.isEmpty)
        let payload = ClubShare.payload(for: stop)
        XCTAssertEqual(payload.clubName, "Kelowna Curling Club")
        XCTAssertEqual(payload.city, "")
        XCTAssertEqual(payload.region, "BC")
        XCTAssertEqual(payload.cityLine, "BC")
        XCTAssertEqual(payload.previewTitle, "Kelowna Curling Club · BC")
        XCTAssertEqual(payload.webURL.absoluteString, "https://davehomeassist.github.io/curl-plan/#stop/kelowna")
        XCTAssertEqual(payload.message, "Kelowna Curling Club\nBC\nhttps://davehomeassist.github.io/curl-plan/#stop/kelowna")
    }

    func testMissingCityAndRegionUsesClubNameOnly() {
        let payload = ClubShare.payload(clubName: "  Sample Club  ", city: "  ", region: "", stopID: "sample-club")
        XCTAssertEqual(payload.clubName, "Sample Club")
        XCTAssertEqual(payload.cityLine, "")
        XCTAssertEqual(payload.previewTitle, "Sample Club")
        XCTAssertEqual(payload.message, "Sample Club\nhttps://davehomeassist.github.io/curl-plan/#stop/sample-club")
    }

    func testCityWithoutRegionOmitsTheComma() {
        let payload = ClubShare.payload(clubName: "Harbor Club", city: "Duluth", region: " ", stopID: "harbor")
        XCTAssertEqual(payload.cityLine, "Duluth")
        XCTAssertEqual(payload.previewTitle, "Harbor Club · Duluth")
    }

    func testSpecialCharactersArePreservedInTitleAndEncodedInTheFallbackURL() {
        let payload = ClubShare.payload(
            clubName: "O'Brien & Sons CC",
            city: "Sault Ste. Marie",
            region: "ON",
            stopID: "obrien sons/club"
        )
        XCTAssertEqual(payload.previewTitle, "O'Brien & Sons CC · Sault Ste. Marie, ON")
        XCTAssertTrue(payload.message.contains("O'Brien & Sons CC"))
        XCTAssertEqual(payload.webURL.absoluteString, "https://davehomeassist.github.io/curl-plan/#stop/obrien%20sons%2Fclub")
        XCTAssertEqual(URLComponents(url: payload.webURL, resolvingAgainstBaseURL: false)?.percentEncodedFragment, "stop/obrien%20sons%2Fclub")
        XCTAssertFalse(payload.webURL.absoluteString.contains(" "))
        XCTAssertFalse(payload.webURL.absoluteString.contains("/club"))
    }

    func testEmptyNameStillProducesAPreviewTitleAndWebLink() {
        let payload = ClubShare.payload(clubName: " ", city: "", region: "", stopID: "unknown")
        XCTAssertEqual(payload.previewTitle, "CurlPlan club")
        XCTAssertEqual(payload.webURL.absoluteString, "https://davehomeassist.github.io/curl-plan/#stop/unknown")
        XCTAssertEqual(payload.message, payload.webURL.absoluteString)
    }
}
