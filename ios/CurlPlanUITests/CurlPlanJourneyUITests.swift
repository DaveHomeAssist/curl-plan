import XCTest

final class CurlPlanJourneyUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    func testUnfollowChangesFollowingFeed() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        func profile() {
            tab("Roster").tap()
            if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].tap() }
            if app.buttons["Search roster"].exists { app.buttons["Search roster"].tap() }
            if app.buttons["Clear roster search"].exists { app.buttons["Clear roster search"].tap() }
            let search = app.textFields["Search your circle"]
            search.tap(); search.typeText("Sam"); hideAuditKeyboard()
            app.buttons["curlplan.curler.sam"].tap()
            XCTAssertTrue(app.buttons["curlplan.profile.follow"].waitForExistence(timeout: 5))
        }
        func searchFollowing() {
            tab("Locker").tap()
            app.buttons["curlplan.feed.following"].tap()
            if app.buttons["Search feed"].exists { app.buttons["Search feed"].tap() }
            if app.buttons["Clear search"].exists { app.buttons["Clear search"].tap() }
            let field = app.textFields["Search the feed"]
            field.tap(); field.typeText("Sam Reid"); hideAuditKeyboard()
        }
        profile()
        let original = app.buttons["curlplan.profile.follow"].label
        if original != "Following" { app.buttons["curlplan.profile.follow"].tap() }
        searchFollowing()
        let post = app.staticTexts["Took the A-final at Kelowna. Ice was lightning all weekend. 🥌"]
        XCTAssertTrue(post.waitForExistence(timeout: 3))
        profile(); app.buttons["curlplan.profile.follow"].tap()
        app.terminate(); app.launch(); profile()
        XCTAssertEqual(app.buttons["curlplan.profile.follow"].label, "+ Follow")
        searchFollowing()
        XCTAssertFalse(post.exists)
        XCTAssertTrue(app.staticTexts["No posts match \"Sam Reid\"."].exists)
        app.buttons["curlplan.feed.discover"].tap()
        XCTAssertTrue(post.waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["curlplan.feed.discover"].value as? String, "Selected")
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A24-unfollow-discover"; proof.lifetime = .keepAlways; add(proof)
        profile()
        if original == "Following" { app.buttons["curlplan.profile.follow"].tap() }
        app.terminate(); app.launch(); profile()
        XCTAssertEqual(app.buttons["curlplan.profile.follow"].label, original)
    }

    func testEventListEmptyUpcomingState() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        let empty = app.staticTexts["No upcoming dated events. Use Add event to plan your next game, practice or bonspiel."]
        guard empty.waitForExistence(timeout: 3) else { throw XCTSkip("Requires an account without upcoming dated events") }
        XCTAssertFalse(app.staticTexts["UPCOMING AND IN PROGRESS"].exists)
        XCTAssertTrue(app.staticTexts["UNDATED EVENTS AND SAMPLES"].exists)
        XCTAssertTrue(app.buttons["curlplan.event.add"].isHittable)
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A31-event-empty-upcoming"; proof.lifetime = .keepAlways; add(proof)
        tapAfterScrolling(app.buttons["curlplan.event.details.sp2"], name: "Sample event detail")
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(empty.waitForExistence(timeout: 3))
    }

    func testEventScreenflowOrientationsAndLargeType() throws {
        defer { app.terminate(); app.launchArguments = []; app.launch(); XCUIDevice.shared.orientation = .portrait }
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        for large in [false, true] {
            app.terminate(); app.launchArguments = large ? ["--large-type-audit"] : []; app.launch()
            for landscape in [false, true] {
                XCUIDevice.shared.orientation = landscape ? .landscapeRight : .portrait
                XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
                tapAfterScrolling(app.buttons["curlplan.event.details.sp2"], name: "Event detail")
                let detailScroll = app.scrollViews["curlplan.event.detail.scroll"]
                func reveal(_ element: XCUIElement) {
                    for _ in 0..<10 {
                        if element.exists && detailScroll.frame.contains(element.frame) && element.isHittable { return }
                        if element.exists && element.frame.midY < detailScroll.frame.minY { detailScroll.swipeDown() }
                        else { detailScroll.swipeUp() }
                    }
                    XCTAssertTrue(element.exists && detailScroll.frame.contains(element.frame) && element.isHittable, "Control must be fully visible inside the detail sheet")
                }
                let going = app.buttons["curlplan.attendance.Going"], considering = app.buttons["curlplan.attendance.Considering"]
                reveal(going)
                XCTAssertFalse(app.staticTexts["Format"].exists, "Planning is initially collapsed")
                if large { XCTAssertGreaterThan(considering.frame.minY, going.frame.minY, "Large text uses stacked attendance controls") }
                let disclosure = app.buttons["curlplan.event.planning.details"]
                reveal(disclosure); disclosure.tap()
                reveal(app.staticTexts["Format"])
                XCTAssertTrue(app.staticTexts["Entry requirements"].exists)
                reveal(disclosure); disclosure.tap()
                XCTAssertFalse(app.staticTexts["Format"].exists)
                let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                proof.name = "A31-event-" + (large ? "large-" : "normal-") + (landscape ? "landscape" : "portrait")
                proof.lifetime = .keepAlways; add(proof)
                reveal(app.buttons["Done"]); app.buttons["Done"].tap()
            }
        }
    }

    func testRosterContactAvailabilityLifecycle() throws {
        XCUIDevice.shared.orientation = .portrait
        let marker = "SPARE20260927B"
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Roster").waitForExistence(timeout: 8)); tab("Roster").tap()
        if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].tap() }
        XCTAssertFalse(app.staticTexts[marker].exists, "Preserve any existing matching contact")
        app.buttons["curlplan.roster.add"].tap()
        func fill(_ label: String, _ value: String) {
            let field = app.textFields[label]
            scrollUntilHittable(field, name: label)
            if field.value as? String == value { return }
            field.tap(); field.typeText(value); hideAuditKeyboard()
        }
        fill("Name", marker)
        app.buttons["Second"].tap()
        fill("Club", "A23 Test Club"); fill("Province", "BC")
        tapAfterScrolling(app.switches["Spare contact"], name: "Spare flag")
        fill("Contact details", "test@example.invalid")
        tapAfterScrolling(app.descendants(matching: .any)["curlplan.roster.availability"].firstMatch, name: "Availability")
        app.buttons["Available"].tap()
        fill("Available from (YYYY-MM-DD)", "2026-10-01")
        fill("Through (YYYY-MM-DD)", "2026-10-03")
        fill("Availability notes", "Evenings after 6")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 4)); app.staticTexts[marker].tap()
        XCTAssertTrue(app.staticTexts["test@example.invalid"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Spare · Available: 2026-10-01 to 2026-10-03 (your note)"].exists)
        app.terminate(); app.launch()
        XCTAssertTrue(app.staticTexts["test@example.invalid"].waitForExistence(timeout: 8))
        tapAfterScrolling(app.buttons["Edit contact"], name: "Edit contact")
        let notes = app.textFields["Availability notes"]
        scrollUntilHittable(notes, name: "Availability notes"); notes.tap()
        notes.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        notes.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "Evenings after 6".count))
        notes.typeText("Evenings after 7"); hideAuditKeyboard(); app.buttons["Save"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(app.staticTexts["Evenings after 7"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Saved on your roster"].exists)
        XCTAssertTrue(app.staticTexts["No shared club history recorded."].exists)
        XCTAssertTrue(app.staticTexts["No game history recorded for this contact."].exists)
        app.buttons["curlplan.detail.back"].tap()
        verifyRosterContactSearch(marker)
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A23-private-spare-contact"; proof.lifetime = .keepAlways; add(proof)
        tapAfterScrolling(app.buttons["Delete contact"], name: "Delete contact")
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["Evenings after 7"].exists)
        app.buttons["Delete contact"].tap(); app.alerts.buttons["Delete contact"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Roster").waitForExistence(timeout: 8)); tab("Roster").tap()
        XCTAssertFalse(app.staticTexts[marker].exists)
    }

    private func verifyRosterContactSearch(_ marker: String) {
        app.buttons["Search roster"].tap()
        let search = app.textFields["Search your circle"]
        for term in [marker, "A23 Test Club", "Second", "Spare", "2026-10-01"] {
            search.tap(); search.typeText(term); hideAuditKeyboard()
            XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 3), "Contact matches \(term)")
            XCTAssertGreaterThanOrEqual(app.buttons["Clear roster search"].frame.height, 44)
            app.buttons["Clear roster search"].tap()
        }
        search.tap(); search.typeText("NO_MATCH_A23_20260927"); hideAuditKeyboard()
        XCTAssertFalse(app.staticTexts[marker].exists)
        XCTAssertTrue(app.staticTexts["No curlers match \"NO_MATCH_A23_20260927\"."].exists)
        app.buttons["Close roster search"].tap()
        XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 3))
        app.staticTexts[marker].tap()
    }

    func testPreparedRosterContactSearch() throws {
        XCUIDevice.shared.orientation = .portrait
        let marker = "SPARE20260927B"
        XCTAssertTrue(tab("Roster").waitForExistence(timeout: 8)); tab("Roster").tap()
        if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].tap() }
        if app.buttons["Close roster search"].exists { app.buttons["Close roster search"].tap() }
        guard app.staticTexts[marker].exists else { throw XCTSkip("Requires the interrupted owned A23 audit contact") }
        app.staticTexts[marker].tap()
        XCTAssertTrue(app.staticTexts["Evenings after 7"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["test@example.invalid"].exists)
        app.buttons["curlplan.detail.back"].tap()
        verifyRosterContactSearch(marker)
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A23-search-restored-contact"; proof.lifetime = .keepAlways; add(proof)
        tapAfterScrolling(app.buttons["Delete contact"], name: "Delete owned audit contact")
        app.alerts.buttons["Delete contact"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Roster").waitForExistence(timeout: 8)); tab("Roster").tap()
        XCTAssertFalse(app.staticTexts[marker].exists)
    }

    func testLocalAttendanceIntentSurvivesRelaunch() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        func openSample() {
            XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
            tapAfterScrolling(app.buttons["curlplan.event.details.sp2"], name: "Sample event details")
            scrollUntilHittable(app.buttons["curlplan.attendance.Going"], name: "Attendance choices")
        }
        openSample()
        let choices = ["Going", "Considering", "Not going"]
        let original = try XCTUnwrap(choices.first { app.buttons["curlplan.attendance." + $0].value as? String == "Selected" })
        for choice in choices {
            app.buttons["curlplan.attendance." + choice].tap()
            app.terminate(); app.launch(); openSample()
            XCTAssertEqual(app.buttons["curlplan.attendance." + choice].value as? String, "Selected")
            XCTAssertTrue(app.staticTexts["Saved on this device only; this does not register you with the organizer."].exists)
        }
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A3-local-attendance"; proof.lifetime = .keepAlways; add(proof)
        app.buttons["curlplan.attendance." + original].tap()
        app.terminate(); app.launch(); openSample()
        XCTAssertEqual(app.buttons["curlplan.attendance." + original].value as? String, "Selected")
    }

    func testLessonTransferAndLinkedResult() throws {
        XCUIDevice.shared.orientation = .portrait
        let marker = "FLOW20260927A", lesson = "Flow lesson balanced finish", resultNote = "Flow result 20260927A"
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        if !app.staticTexts[marker].exists {
            app.buttons["curlplan.event.add"].tap()
            let name = app.textFields["Name"], current = name.value as? String ?? ""
            guard ["", "League game", "Draft 11A1F039", marker].contains(current) else { throw XCTSkip("Preserve event draft") }
            name.tap(); name.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
            name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count)); name.typeText(marker); hideAuditKeyboard()
            let location = app.textFields["Location"]
            let oldLocation = location.value as? String ?? ""
            location.tap(); location.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
            location.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: oldLocation.count)); location.typeText("Flow club"); hideAuditKeyboard()
            app.buttons["Save"].tap()
        }
        XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 4))
        tab("Locker").tap()
        if !app.staticTexts[lesson].exists {
            app.buttons["curlplan.compose.open"].tap()
            let note = app.textFields["What's the word?"]
            guard note.exists, ["", lesson].contains(note.value as? String ?? "") else { throw XCTSkip("Preserve composer draft") }
            if note.value as? String != lesson { note.tap(); note.typeText(lesson); hideAuditKeyboard() }
            app.buttons["Post"].tap()
        }
        XCTAssertTrue(app.staticTexts[lesson].waitForExistence(timeout: 4))
        app.buttons["Use in game preparation"].firstMatch.tap()
        app.descendants(matching: .any)["curlplan.prepare.event"].firstMatch.tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", marker)).firstMatch.tap()
        app.buttons["Add lesson to preparation"].tap()
        XCTAssertTrue(app.staticTexts["Lesson saved to game preparation."].waitForExistence(timeout: 4))
        app.buttons["View game preparation"].tap()
        XCTAssertTrue(app.staticTexts["Lesson for this game: " + lesson].waitForExistence(timeout: 4))
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.event.details.sp-")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Lesson for this game: " + lesson].exists)
        app.terminate(); app.launch(); XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        if !app.staticTexts[resultNote].exists {
            app.buttons["curlplan.compose.open"].tap(); app.buttons["Result"].tap()
            app.descendants(matching: .any)["curlplan.result.event"].firstMatch.tap()
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", marker)).firstMatch.tap()
            for (label,value) in [("For","8"),("Against","3"),("Opponent","Flow opponent"),("Note (optional)",resultNote)] {
                let field=app.textFields[label]; field.tap(); field.typeText(value); hideAuditKeyboard()
            }
            app.buttons["Post"].tap()
        }
        app.terminate(); app.launch(); XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        XCTAssertTrue(app.staticTexts[resultNote].waitForExistence(timeout: 4))
        app.buttons["Event: " + marker].tap()
        XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "8–3 vs Flow opponent")).firstMatch.exists)
        let proof=XCTAttachment(screenshot:XCUIScreen.main.screenshot());proof.name="A16-A20-linked-event";proof.lifetime = .keepAlways;add(proof)
        app.buttons["Delete event"].tap(); app.alerts.buttons["Delete event"].tap()
        app.terminate(); app.launch(); XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        XCTAssertTrue(app.staticTexts["Event: " + marker + " (removed)"].waitForExistence(timeout: 4))
        for text in [resultNote, lesson] {
            XCTAssertTrue(app.staticTexts[text].exists)
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.post.actions.")).firstMatch.tap()
            app.buttons["Delete post"].tap(); app.alerts.buttons["Delete post"].tap()
        }
        app.terminate(); app.launch(); XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        XCTAssertFalse(app.staticTexts[resultNote].exists); XCTAssertFalse(app.staticTexts[lesson].exists)
    }

    func testVisitDraftRecoveryAndDiscard() throws { try verifyContributionDraftRecovery(["Log visit"]) }
    func testIceDraftRecoveryAndDiscard() throws { try verifyContributionDraftRecovery(["Ice read"]) }

    private func verifyContributionDraftRecovery(_ actions: [String]) throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        for action in actions {
            app.open(URL(string: "curlplan://stop/kelowna")!)
            XCTAssertTrue(app.buttons[action].waitForExistence(timeout: 8)); app.buttons[action].tap()
            let note = app.textFields["Note (optional)"]
            XCTAssertTrue(note.waitForExistence(timeout: 4))
            guard (note.value as? String ?? "").isEmpty else { throw XCTSkip("Preserve existing contribution draft") }
            if action == "Ice read" {
                guard ["", "4–5"].contains(app.textFields["Curl (ft)"].value as? String ?? ""),
                      ["", "e.g. 3 or A"].contains(app.textFields["Sheet (optional)"].value as? String ?? "") else { throw XCTSkip("Preserve existing ice draft") }
            } else {
                guard app.textFields["Date"].value as? String == "Today" else { throw XCTSkip("Preserve existing visit draft") }
            }
            let marker = "Recovery " + UUID().uuidString.prefix(8)
            note.tap(); note.typeText(marker); hideAuditKeyboard()
            app.buttons["Close"].tap(); app.terminate(); app.launch()
            app.open(URL(string: "curlplan://stop/kelowna")!)
            XCTAssertTrue(app.buttons[action].waitForExistence(timeout: 8)); app.buttons[action].tap()
            XCTAssertEqual(app.textFields["Note (optional)"].value as? String, marker)
            app.buttons["Discard draft"].tap(); app.alerts.buttons["Keep draft"].tap()
            XCTAssertEqual(app.textFields["Note (optional)"].value as? String, marker)
            let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            proof.name = "A30-" + action + "-draft"; proof.lifetime = .keepAlways; add(proof)
            app.buttons["Discard draft"].tap(); app.alerts.buttons["Discard draft"].tap()
            app.terminate(); app.launch(); app.open(URL(string: "curlplan://stop/kelowna")!)
            XCTAssertTrue(app.buttons[action].waitForExistence(timeout: 8)); app.buttons[action].tap()
            XCTAssertEqual(app.textFields["Note (optional)"].value as? String, "")
            app.buttons["Close"].tap(); app.terminate(); app.launch()
        }
    }

    func testPracticeCreateRecoverEditAndDelete() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        app.buttons["curlplan.compose.open"].tap()
        let note = app.textFields["What's the word?"]
        guard note.exists, (note.value as? String ?? "").isEmpty else {
            throw XCTSkip("Preserve existing composer draft")
        }
        app.buttons["Practice"].tap()
        let marker = "Practice " + UUID().uuidString.prefix(8)
        for (label, value) in [("Practice date (YYYY-MM-DD)", "2026-09-27"), ("Duration (minutes)", "45"),
                               ("Drills", marker), ("Focus", "Release"), ("Observations", "Balanced finish")] {
            let field = app.textFields[label]
            field.tap(); field.typeText(value); hideAuditKeyboard()
        }
        app.buttons["Close"].tap(); app.terminate(); app.launch()
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        app.buttons["curlplan.compose.open"].tap()
        XCTAssertEqual(app.textFields["Drills"].value as? String, marker)
        XCTAssertEqual(app.textFields["Duration (minutes)"].value as? String, "45")
        XCTAssertEqual(app.textFields["Observations"].value as? String, "Balanced finish")
        app.buttons["Post"].tap()
        let summary = "Practice · 2026-09-27 · 45 minutes\nFocus: Release\nDrills: " + marker + "\nBalanced finish"
        XCTAssertTrue(app.staticTexts[summary].waitForExistence(timeout: 4))
        let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.post.actions.")).firstMatch
        actions.tap(); app.buttons["Edit post"].tap()
        let observations = app.textFields["Observations"]
        XCTAssertEqual(observations.value as? String, "Balanced finish")
        observations.tap(); observations.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        observations.typeText(" next game"); hideAuditKeyboard()
        app.buttons["Save changes"].tap(); app.terminate(); app.launch()
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        XCTAssertTrue(app.staticTexts[summary + " next game"].waitForExistence(timeout: 4))
        app.buttons["Use in game preparation"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Balanced finish next game"].waitForExistence(timeout: 4))
        app.buttons["Cancel"].tap()
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A19-practice-recovered"; proof.lifetime = .keepAlways; add(proof)
        actions.tap(); app.buttons["Delete post"].tap(); app.alerts.buttons["Delete post"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        XCTAssertFalse(app.staticTexts[summary + " next game"].exists)
    }

    func testEventOverlapWarningAndReschedule() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        tab("Spiels").tap()
        let marker = "OVERLAP " + UUID().uuidString.prefix(8)
        let details = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.event.details."))
        func create(_ title: String, expectingConflict: Bool) throws -> String {
            let before = Set(details.allElementsBoundByIndex.map(\.identifier))
            app.buttons["curlplan.event.add"].tap()
            let name = app.textFields["Name"]
            guard ["", "League game"].contains(name.value as? String ?? "") else { throw XCTSkip("Preserve event draft") }
            name.tap(); name.typeText(title); hideAuditKeyboard()
            app.textFields["Location"].tap(); app.textFields["Location"].typeText("Overlap audit club"); hideAuditKeyboard()
            if expectingConflict {
                let warning = app.staticTexts["curlplan.event.conflicts"]
                let scroll = app.scrollViews["curlplan.editor.scroll"]
                for _ in 0..<6 {
                    if warning.exists && scroll.frame.contains(warning.frame) && warning.isHittable { break }
                    scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.85))
                        .press(forDuration: 0.05, thenDragTo: scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.2)))
                }
                XCTAssertTrue(warning.label.contains(marker + " A"))
                let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                proof.name = "A15-overlap-warning"; proof.lifetime = .keepAlways; add(proof)
            }
            app.buttons["Save"].tap()
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 4))
            let added = details.allElementsBoundByIndex.map(\.identifier).filter { !before.contains($0) }
            XCTAssertEqual(added.count, 1); return try XCTUnwrap(added.first)
        }
        let first = try create(marker + " A", expectingConflict: false)
        let second = try create(marker + " B", expectingConflict: true)
        app.terminate(); app.launch(); tab("Spiels").tap(); app.buttons[second].tap()
        XCTAssertTrue(app.staticTexts["Overlaps with: " + marker + " A"].exists)
        app.buttons["Edit event"].tap()
        app.datePickers["curlplan.event.starts"].buttons.firstMatch.tap()
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: Date()))
        let day = DateFormatter(); day.locale = Locale(identifier: "en_US"); day.dateFormat = "EEEE, MMMM d"
        let choice = app.buttons[day.string(from: tomorrow)]
        if !choice.exists { app.buttons["DatePicker.NextMonth"].tap() }
        choice.tap()
        if app.buttons["PopoverDismissRegion"].exists { app.buttons["PopoverDismissRegion"].tap() }
        XCTAssertFalse(app.staticTexts["curlplan.event.conflicts"].exists)
        app.buttons["Save"].tap()
        app.terminate(); app.launch(); tab("Spiels").tap(); app.buttons[second].tap()
        XCTAssertFalse(app.staticTexts["Overlaps with: " + marker + " A"].exists)
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A15-overlap-resolved"; proof.lifetime = .keepAlways; add(proof)
        app.buttons["Delete event"].tap(); app.alerts.buttons["Delete event"].tap()
        app.buttons[first].tap(); app.buttons["Delete event"].tap(); app.alerts.buttons["Delete event"].tap()
        app.terminate(); app.launch(); tab("Spiels").tap()
        XCTAssertFalse(app.buttons[first].exists); XCTAssertFalse(app.buttons[second].exists)
    }

    func testEventDatePickerInteraction() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        tab("Spiels").tap()
        let details = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.event.details."))
        let before = Set(details.allElementsBoundByIndex.map(\.identifier))
        app.buttons["curlplan.event.add"].tap()
        let name = app.textFields["Name"]
        guard ["", "League game"].contains(name.value as? String ?? "") else { throw XCTSkip("Preserve existing event draft") }
        let marker = "DATE " + UUID().uuidString.prefix(8)
        name.tap(); name.typeText(marker); hideAuditKeyboard()
        app.textFields["Location"].tap(); app.textFields["Location"].typeText("Date audit club"); hideAuditKeyboard()
        let day = DateFormatter(); day.locale = Locale(identifier: "en_US"); day.dateFormat = "EEEE, MMMM d"
        let short = DateFormatter(); short.locale = day.locale; short.dateFormat = "MMM d, yyyy"
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: Date()))
        let later = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 2, to: Date()))
        func selectStart(_ date: Date) {
            let starts = app.datePickers["curlplan.event.starts"]
            starts.buttons.firstMatch.tap()
            let choice = app.buttons[day.string(from: date)]
            if !choice.exists { app.buttons["DatePicker.NextMonth"].tap() }
            XCTAssertTrue(choice.waitForExistence(timeout: 3)); choice.tap()
            if app.buttons["PopoverDismissRegion"].exists { app.buttons["PopoverDismissRegion"].tap() }
            XCTAssertTrue(starts.buttons[short.string(from: date)].exists)
            XCTAssertTrue(app.datePickers["curlplan.event.ends"].buttons[short.string(from: date)].exists, "Moving start preserves duration and moves the end")
        }
        selectStart(tomorrow)
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 4))
        let added = details.allElementsBoundByIndex.map(\.identifier).filter { !before.contains($0) }
        XCTAssertEqual(added.count, 1); let detailID = try XCTUnwrap(added.first)
        app.terminate(); app.launch(); tab("Spiels").tap()
        app.buttons[detailID].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", short.string(from: tomorrow))).firstMatch.exists)
        app.buttons["Edit event"].tap()
        selectStart(later); app.buttons["Save"].tap()
        app.terminate(); app.launch(); tab("Spiels").tap(); app.buttons[detailID].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", short.string(from: later))).firstMatch.exists)
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A12-date-rescheduled"; proof.lifetime = .keepAlways; add(proof)
        app.buttons["Delete event"].tap(); app.alerts.buttons["Delete event"].tap()
        app.terminate(); app.launch(); tab("Spiels").tap()
        XCTAssertFalse(app.buttons[detailID].exists)
    }

    func testEventPlanningEntryAndCorrection() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        tab("Spiels").tap()
        func scrollUntilHittable(_ element: XCUIElement, name: String) {
            let editor = app.scrollViews["curlplan.editor.scroll"]
            let detail = app.scrollViews["curlplan.event.detail.scroll"]
            let scroll = editor.exists ? editor : (detail.exists ? detail : app.scrollViews.firstMatch)
            for _ in 0..<12 {
                if element.exists && scroll.frame.contains(element.frame) && element.isHittable { return }
                let frame = element.exists ? element.frame : .zero
                print("PLANNING REVEAL \(name): element=\(frame) viewport=\(scroll.frame)")
                if !frame.isEmpty && frame.midY < scroll.frame.minY { scroll.swipeDown() }
                else {
                    scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.85))
                        .press(forDuration: 0.05, thenDragTo: scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.20)))
                }
            }
            let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            proof.name = "planning-unreachable-" + name; proof.lifetime = .keepAlways; add(proof)
            XCTFail("Could not reveal " + name)
        }
        func tapAfterScrolling(_ element: XCUIElement, name: String) { scrollUntilHittable(element, name: name); element.tap() }
        func fill(_ label: String, _ value: String) {
            let field = app.textFields[label]
            scrollUntilHittable(field, name: label)
            if field.value as? String == value { return }
            field.tap(); field.typeText(value); hideAuditKeyboard()
        }
        let fields = [("Format", "Eight ends"), ("Entry requirements", "Confirm eligibility"),
                      ("Organizer", "Audit organizer"), ("Draw schedule", "Friday draw at 7"),
                      ("Travel", "Carpool from club"), ("Accommodation", "Two rooms requested"),
                      ("Team arrangements", "Confirm four players")]
        let detailID: String
        if app.buttons["curlplan.event.details.sp-f8f71f4c"].exists {
            XCTAssertTrue(app.staticTexts["PLAN 786A7960"].exists)
            detailID = "curlplan.event.details.sp-f8f71f4c"
        } else {
            let details = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.event.details."))
            let before = Set(details.allElementsBoundByIndex.map(\.identifier))
            app.buttons["curlplan.event.add"].tap()
            let name = app.textFields["Name"]
            let existingName = name.value as? String ?? ""
            guard ["", "League game", "PLAN 786A7960"].contains(existingName) else { throw XCTSkip("Preserve existing event draft") }
            let marker = existingName == "PLAN 786A7960" ? existingName : "PLAN " + UUID().uuidString.prefix(8)
            fill("Name", marker); fill("Location", "Planning audit club")
            tapAfterScrolling(app.buttons["curlplan.event.planning.editor"], name: "Planning fields")
            for (label, value) in fields { fill(label, value) }
            app.buttons["Save"].tap()
            XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 4))
            let added = details.allElementsBoundByIndex.map(\.identifier).filter { !before.contains($0) }
            XCTAssertEqual(added.count, 1)
            detailID = try XCTUnwrap(added.first)
        }
        app.terminate(); app.launch(); tab("Spiels").tap()
        tapAfterScrolling(app.buttons[detailID], name: "Saved planning event")
        tapAfterScrolling(app.buttons["curlplan.event.planning.details"], name: "Saved planning")
        for (_, value) in fields { scrollUntilHittable(app.staticTexts[value], name: value); XCTAssertTrue(app.staticTexts[value].exists) }
        tapAfterScrolling(app.buttons["Edit event"], name: "Edit planning event")
        tapAfterScrolling(app.buttons["curlplan.event.planning.editor"], name: "Edit planning fields")
        let organizer = app.textFields["Organizer"]
        scrollUntilHittable(organizer, name: "Organizer")
        XCTAssertEqual(organizer.value as? String, "Audit organizer")
        organizer.tap(); organizer.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        organizer.typeText(" corrected"); hideAuditKeyboard(); app.buttons["Save"].tap()
        app.terminate(); app.launch(); tab("Spiels").tap()
        tapAfterScrolling(app.buttons[detailID], name: "Corrected event")
        tapAfterScrolling(app.buttons["curlplan.event.planning.details"], name: "Corrected planning")
        scrollUntilHittable(app.staticTexts["Audit organizer corrected"], name: "Saved correction")
        XCTAssertTrue(app.staticTexts["Audit organizer corrected"].exists)
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A13-A14-planning-persisted"; proof.lifetime = .keepAlways; add(proof)
        tapAfterScrolling(app.buttons["Delete event"], name: "Delete owned test event")
        app.alerts.buttons["Delete event"].tap()
        app.terminate(); app.launch(); tab("Spiels").tap()
        XCTAssertFalse(app.buttons[detailID].exists)
    }

    func testEventPlanningFieldsAreReachable() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        app.buttons["curlplan.event.add"].tap()
        let disclosure = app.buttons["Event details and trip planning"]
        XCTAssertTrue(disclosure.waitForExistence(timeout: 4))
        disclosure.tap()
        XCTAssertTrue(app.textFields["Format"].exists)
        XCTAssertTrue(app.textFields["Entry requirements"].exists)
        XCTAssertTrue(app.textFields["Organizer"].exists)
        XCTAssertTrue(app.textFields["Draw schedule"].exists)
        XCTAssertTrue(app.textFields["Travel"].exists)
        XCTAssertTrue(app.textFields["Accommodation"].exists)
        XCTAssertTrue(app.textFields["Team arrangements"].exists)
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A13-A14-planning-fields"; proof.lifetime = .keepAlways; add(proof)
        app.buttons["Close"].tap()
    }

    func testEventDraftSurvivesRelaunchAndDiscard() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        app.buttons["curlplan.event.add"].tap()
        let name = app.textFields["Name"]
        let marker = "Draft 11A1F039"
        let current = name.value as? String ?? ""
        guard current.isEmpty || current == "League game" || current == marker else {
            throw XCTSkip("Preserve existing event draft")
        }
        if current != marker {
            name.tap(); name.typeText(marker); hideAuditKeyboard()
            app.textFields["Location"].tap(); app.textFields["Location"].typeText("Sheet 4"); hideAuditKeyboard()
        }
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        app.buttons["curlplan.event.add"].tap()
        XCTAssertEqual(app.textFields["Name"].value as? String, marker)
        XCTAssertEqual(app.textFields["Location"].value as? String, "Sheet 4")
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A30-event-draft-recovery"; proof.lifetime = .keepAlways; add(proof)
        app.buttons["Discard draft"].tap()
        app.buttons["Keep draft"].tap()
        XCTAssertEqual(app.textFields["Name"].value as? String, marker)
        app.buttons["Discard draft"].tap()
        app.buttons["curlplan.event.discard.confirm"].firstMatch.tap()
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.buttons["Close"])
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 4), .completed)
        app.buttons["curlplan.event.add"].tap()
        XCTAssertTrue(app.textFields["Name"].waitForExistence(timeout: 4))
        XCTAssertNotEqual(app.textFields["Name"].value as? String, marker)
        app.buttons["Close"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        app.buttons["curlplan.event.add"].tap()
        XCTAssertTrue(app.textFields["Name"].waitForExistence(timeout: 4))
        XCTAssertNotEqual(app.textFields["Name"].value as? String, marker)
        app.buttons["Close"].tap()
    }

    func testEventCreateEditAndDelete() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        app.buttons["curlplan.event.add"].tap()
        let marker = "Event " + UUID().uuidString.prefix(8)
        app.textFields["Name"].tap(); app.textFields["Name"].typeText(marker); hideAuditKeyboard()
        app.textFields["Location"].tap(); app.textFields["Location"].typeText("Club sheet 2"); hideAuditKeyboard()
        XCTAssertEqual(app.datePickers.count, 2)
        app.buttons["Save"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        XCTAssertTrue(app.staticTexts[marker].waitForExistence(timeout: 4))
        let detail = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.event.details.sp-")).firstMatch
        detail.tap(); app.buttons["Edit event"].tap()
        let name = app.textFields["Name"]
        XCTAssertEqual(name.value as? String, marker)
        name.tap(); name.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        name.typeText(" corrected"); hideAuditKeyboard()
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts[marker + " corrected"].waitForExistence(timeout: 4))
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A11-dated-event"; proof.lifetime = .keepAlways; add(proof)
        app.buttons["Delete event"].tap(); app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts[marker + " corrected"].exists)
        app.buttons["Delete event"].tap(); app.alerts.buttons["Delete event"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 8)); tab("Spiels").tap()
        XCTAssertFalse(app.staticTexts[marker + " corrected"].exists)
    }

    func testBackupExportAndImportControls() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 8)); tab("Passport").tap()
        if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].tap() }
        app.buttons["Open settings"].tap()
        let backup = app.buttons["Backup and restore"]
        for _ in 0..<3 { if backup.isHittable { break }; app.swipeUp() }
        backup.tap()
        XCTAssertTrue(app.buttons["Choose backup to restore"].waitForExistence(timeout: 4))
        app.buttons["Export backup"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        let local = app.cells["DOC.sidebar.item.On My iPad"]
        XCTAssertTrue(local.waitForExistence(timeout: 5)); local.tap()
        let name = "CurlPlan A29 " + UUID().uuidString.prefix(8)
        let filename = app.textFields.firstMatch
        let old = filename.value as? String ?? ""
        filename.tap(); filename.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count) + name)
        app.buttons["Move"].tap()
        XCTAssertTrue(app.staticTexts["Backup exported."].waitForExistence(timeout: 8))
        app.buttons["Choose backup to restore"].tap()
        XCTAssertTrue(local.waitForExistence(timeout: 5)); local.tap()
        let file = app.cells.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(file.waitForExistence(timeout: 8)); file.tap()
        XCTAssertTrue(app.buttons["Replace device records"].waitForExistence(timeout: 8))
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A29-restore-preview"; proof.lifetime = .keepAlways; add(proof)
        app.buttons["Replace device records"].tap()
        XCTAssertTrue(app.buttons["curlplan.backup.confirm"].waitForExistence(timeout: 4))
        app.buttons["curlplan.backup.confirm"].tap()
        XCTAssertTrue(app.staticTexts["Records restored. Previous records are available above."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Preview previous device records"].exists)
        app.buttons["Done"].tap()
    }

    func testSavedIceReadingLandscapeLayout() throws {
        XCUIDevice.shared.orientation = .landscapeRight
        app.open(URL(string: "curlplan://stop/kelowna")!)
        XCTAssertTrue(app.staticTexts["ICE READ"].waitForExistence(timeout: 8))
        let saved = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Sheet A21 ", "A21 draw weight check")).firstMatch
        guard saved.exists else { throw XCTSkip("Requires the preceding physical ice reading journey") }
        for _ in 0..<4 {
            if saved.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(saved.isHittable)
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A21-landscape-screen"; proof.lifetime = .keepAlways; add(proof)
    }

    func testIceReadingDateAndSheetRecovery() throws {
        XCUIDevice.shared.orientation = .landscapeRight
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        app.open(URL(string: "curlplan://stop/kelowna")!)
        XCTAssertTrue(app.buttons["Ice read"].waitForExistence(timeout: 8))
        app.buttons["Ice read"].tap()
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 4))
        let marker = "A21 " + UUID().uuidString.prefix(8)
        let sheet = app.textFields["Sheet (optional)"]
        sheet.tap(); sheet.typeText(marker); hideAuditKeyboard()
        let curl = app.textFields["Curl (ft)"]
        if !curl.isHittable { app.swipeUp() }
        curl.tap(); curl.typeText("4"); hideAuditKeyboard()
        let note = app.textFields["Note (optional)"]
        if !note.isHittable { app.swipeUp() }
        note.tap(); note.typeText("A21 draw weight check"); hideAuditKeyboard()
        app.buttons["Save"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(app.staticTexts["ICE READ"].waitForExistence(timeout: 8))
        let saved = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Sheet " + marker)).firstMatch
        for _ in 0..<4 {
            if saved.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(saved.exists)
        XCTAssertFalse(saved.label.contains("Date not recorded"))
        XCTAssertTrue(saved.label.contains("A21 draw weight check"))
        let proof = XCTAttachment(screenshot: app.screenshot())
        proof.name = "A21-ice-date-sheet-relaunch"; proof.lifetime = .keepAlways; add(proof)
    }

    func testPersonalResultTotalsAfterCorrectionAndDeletion() throws {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 8))
        tab("Passport").tap()
        if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].tap() }
        let games = app.descendants(matching: .any)["curlplan.stats.games"].firstMatch
        XCTAssertTrue(games.waitForExistence(timeout: 4))
        let baseline = try XCTUnwrap(Int(games.value as? String ?? ""))
        tab("Locker").tap(); app.buttons["curlplan.compose.open"].tap()
        let note = app.textFields["What's the word?"]
        guard note.exists, (note.value as? String ?? "").isEmpty else {
            throw XCTSkip("Preserve an existing composer draft")
        }
        let marker = "Score " + UUID().uuidString.prefix(8)
        app.buttons["Result"].tap()
        let score = app.textFields["For"]
        score.tap(); score.typeText("8"); hideAuditKeyboard()
        app.textFields["Against"].tap(); app.textFields["Against"].typeText("2"); hideAuditKeyboard()
        app.textFields["Opponent"].tap(); app.textFields["Opponent"].typeText(marker); hideAuditKeyboard()
        app.buttons["Post"].tap()
        tab("Passport").tap()
        XCTAssertEqual(games.value as? String, String(baseline + 1))
        tab("Locker").tap()
        let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.post.actions.")).firstMatch
        actions.tap(); app.buttons["Edit post"].tap()
        XCTAssertEqual(app.textFields["Opponent"].value as? String, marker)
        score.tap(); score.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        score.typeText(XCUIKeyboardKey.delete.rawValue + "1"); hideAuditKeyboard()
        app.buttons["Save changes"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        actions.tap(); app.buttons["Edit post"].tap()
        XCTAssertEqual(score.value as? String, "1")
        XCTAssertEqual(app.textFields["Against"].value as? String, "2")
        app.buttons["Close"].tap()
        tab("Passport").tap()
        XCTAssertEqual(games.value as? String, String(baseline + 1))
        let proof = XCTAttachment(screenshot: app.screenshot())
        proof.name = "A18-personal-result-totals"; proof.lifetime = .keepAlways; add(proof)
        tab("Locker").tap(); actions.tap(); app.buttons["Delete post"].tap()
        app.alerts.buttons["Delete post"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 8)); tab("Passport").tap()
        XCTAssertEqual(games.value as? String, String(baseline))
    }

    func testOwnedNoteCorrectionAndDraftRecovery() throws {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8))
        tab("Locker").tap()
        app.buttons["curlplan.compose.open"].tap()
        let field = app.textFields["What's the word?"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        let existing = field.value as? String ?? ""
        guard existing.isEmpty else { throw XCTSkip("Preserve an existing composer draft; use a dedicated empty draft to run this test") }
        let original = "CPFIX typo " + UUID().uuidString.prefix(8)
        field.tap(); field.typeText(original)
        hideAuditKeyboard()
        // Real interactive dismissal: the draft must survive the sheet and process.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.2)).tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8))
        tab("Locker").tap(); app.buttons["curlplan.compose.open"].tap()
        XCTAssertEqual(field.value as? String, original)
        app.buttons["Post"].tap()
        XCTAssertTrue(app.staticTexts[original].waitForExistence(timeout: 4))
        let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.post.actions.")).firstMatch
        actions.tap(); app.buttons["Edit post"].tap()
        XCTAssertEqual(field.value as? String, original)
        let corrected = original.replacingOccurrences(of: "typo", with: "corrected")
        field.tap()
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: original.count))
        field.typeText(corrected)
        hideAuditKeyboard()
        app.buttons["Save changes"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        XCTAssertTrue(app.staticTexts[corrected].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts[original].exists)
        app.buttons["Search feed"].tap()
        let search = app.textFields["Search the feed"]
        search.tap(); search.typeText(corrected); hideAuditKeyboard()
        XCTAssertTrue(app.staticTexts[corrected].exists)
        app.buttons["Clear search"].tap()
        XCTAssertEqual(search.value as? String, "Search the feed")
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A2-corrected-note-relaunch"; proof.lifetime = .keepAlways; add(proof)
        actions.tap(); app.buttons["Delete post"].tap()
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts[corrected].exists)
        actions.tap(); app.buttons["Delete post"].tap()
        app.alerts.buttons["Delete post"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 8)); tab("Locker").tap()
        XCTAssertFalse(app.staticTexts[corrected].exists)
        app.buttons["curlplan.compose.open"].tap()
        XCTAssertEqual(field.value as? String, "", "Published/deleted drafts must not reappear")
        app.buttons["Close"].tap()
    }

    func testClubReviewCorrectionAndRecovery() throws {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 8))
        tab("Passport").tap(); app.buttons["curlplan.stop.kelowna"].tap()
        app.buttons["curlplan.club.tab.community"].tap()
        app.buttons["curlplan.club.review"].tap()
        let field = app.textFields["Review"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        guard (field.value as? String ?? "").isEmpty else { throw XCTSkip("Preserve existing review draft") }
        let original = "Review " + UUID().uuidString.prefix(8)
        field.tap(); field.typeText(original); hideAuditKeyboard()
        app.buttons["Save"].tap()
        let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.review.actions.")).firstMatch
        for _ in 0..<5 {
            if actions.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(actions.isHittable)
        actions.tap(); app.buttons["Edit review"].tap()
        XCTAssertEqual(field.value as? String, original)
        field.tap(); field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(" corrected"); hideAuditKeyboard()
        app.buttons["2 stars"].tap()
        app.buttons["Close"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 8))
        tab("Passport").tap(); app.buttons["curlplan.stop.kelowna"].tap()
        app.buttons["curlplan.club.tab.community"].tap()
        for _ in 0..<5 {
            if actions.isHittable { break }
            app.swipeUp()
        }
        actions.tap(); app.buttons["Edit review"].tap()
        XCTAssertEqual(field.value as? String, original + " corrected")
        XCTAssertEqual(app.buttons["2 stars"].value as? String, "Selected rating")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts[original + " corrected"].waitForExistence(timeout: 3))
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "A22-corrected-review"; proof.lifetime = .keepAlways; add(proof)
        actions.tap(); app.buttons["Delete review"].tap()
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts[original + " corrected"].exists)
        actions.tap(); app.buttons["Delete review"].tap()
        app.alerts.buttons["Delete review"].tap()
        XCTAssertFalse(app.staticTexts[original + " corrected"].exists)
    }

    func testSafariTypingControlOnIPad() throws {
        guard let url = ProcessInfo.processInfo.environment["CURLPLAN_WEB_TYPING_CONTROL_URL"] else {
            throw XCTSkip("Requires a plain textarea control on the physical iPad")
        }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        safari.activate()
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        safari.buttons["NewTabButton"].tap(); safari.buttons["Address"].tap()
        let address = safari.textFields.firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 4))
        address.tap(); address.typeText(url + "\n")
        let field = safari.textViews.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "Safari-keyboard-control"; proof.lifetime = .keepAlways; add(proof)
        tapSafariLetters("webfix", into: field, in: safari)
        XCTAssertEqual((field.value as? String)?.lowercased(), "webfix", "Plain HTML control, visible keyboard input")
    }

    func testDetailLinksResumeAndMessageClose() throws {
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        app.open(URL(string: "curlplan://stop/kelowna")!)
        XCTAssertTrue(app.staticTexts["ICE READ"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Share club link"].exists)
        app.terminate(); app.launch()
        XCTAssertTrue(app.staticTexts["ICE READ"].waitForExistence(timeout: 8))
        app.open(URL(string: "curlplan://curler/sam")!)
        XCTAssertTrue(app.buttons["Share curler link"].waitForExistence(timeout: 8))
        app.buttons["Message"].tap()
        XCTAssertTrue(app.buttons["curlplan.thread.close"].waitForExistence(timeout: 3))
        app.buttons["curlplan.thread.close"].tap()
        XCTAssertTrue(app.buttons["Share curler link"].exists)
        app.open(URL(string: "curlplan://stop/missing")!)
        XCTAssertTrue(app.alerts["Link unavailable"].waitForExistence(timeout: 5))
        app.alerts.buttons["OK"].tap()
        tab("Passport").tap()
        if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].tap() }
        app.buttons["Open settings"].tap()
        XCTAssertTrue(app.buttons["curlplan.classic.open"].exists)
        app.buttons["curlplan.classic.open"].tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.buttons["Game Planner"].waitForExistence(timeout: 12))
        app.activate()
        XCTAssertTrue(app.buttons["Close settings"].waitForExistence(timeout: 5))
        let proof = XCTAttachment(screenshot: app.screenshot())
        proof.name = "A10-classic-return"; proof.lifetime = .keepAlways; add(proof)
        app.buttons["Close settings"].tap()
    }

    // Opt-in physical iPad check against a bounded local preview URL.
    func testDemoGateAndAccountLimitsOnDevice() throws {
        XCUIDevice.shared.orientation = .portrait
        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        app.open(URL(string: "curlplan://stop/kelowna")!)
        XCTAssertTrue(app.buttons["curlplan.detail.back"].waitForExistence(timeout: 8))
        app.buttons["curlplan.detail.back"].tap(); app.buttons["Open settings"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "DEMO SESSION")).firstMatch.exists)
        XCTAssertGreaterThanOrEqual(app.buttons["Sign out"].frame.height, 44)
        confirmSignOut()
        XCTAssertTrue(enter.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Accounts and cloud sync are not live yet")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Real account recovery, deletion, and cross-device restore")).firstMatch.exists)
        XCTAssertEqual(app.secureTextFields.count, 0); XCTAssertEqual(app.textFields.count, 0)
        capture("A6-native-demo-gate")
        app.terminate(); app.launch(); XCTAssertTrue(enter.waitForExistence(timeout: 5))
        enter.tap(); XCTAssertTrue(tab("Passport").waitForExistence(timeout: 5))
        app.terminate(); app.launch(); XCTAssertTrue(tab("Passport").waitForExistence(timeout: 5))
        XCTAssertFalse(enter.exists)
    }

    func testWebDemoGateAndAccountLimits() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else { throw XCTSkip("Requires iPad preview") }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        func restart() {
            safari.terminate(); safari.launch()
            safari.open(URL(string: previewURL + "?gate=" + UUID().uuidString + "#passport")!)
        }
        restart()
        let enter = safari.buttons["Explore the demo"]
        if enter.waitForExistence(timeout: 2) { enter.tap() }
        XCTAssertTrue(safari.descendants(matching: .any)["Settings"].firstMatch.waitForExistence(timeout: 8)); safari.descendants(matching: .any)["Settings"].firstMatch.tap()
        XCTAssertTrue(safari.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Demo session")).firstMatch.exists)
        let settingsProof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        settingsProof.name = "A6-web-settings"; settingsProof.lifetime = .keepAlways; add(settingsProof)
        safari.buttons["Sign out"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(safari.staticTexts["Your local season data remains on this device."].waitForExistence(timeout: 5))
        safari.buttons["Sign out now"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(enter.waitForExistence(timeout: 5))
        XCTAssertTrue(safari.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Accounts and cloud sync are not live yet")).firstMatch.exists)
        XCTAssertTrue(safari.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Real account recovery, deletion, and cross-device restore")).firstMatch.exists)
        XCTAssertEqual(safari.webViews.firstMatch.secureTextFields.count, 0)
        XCTAssertEqual(safari.webViews.firstMatch.textFields.count, 0)
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A6-web-demo-gate"; proof.lifetime = .keepAlways; add(proof)
        restart(); XCTAssertTrue(enter.waitForExistence(timeout: 5))
        enter.tap(); XCTAssertTrue(safari.descendants(matching: .any)["Settings"].firstMatch.waitForExistence(timeout: 5))
        restart(); XCTAssertTrue(safari.descendants(matching: .any)["Settings"].firstMatch.waitForExistence(timeout: 5)); XCTAssertFalse(enter.exists)
    }

    func testWebLessonTransferPreservesPreparationAndDraft() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else { throw XCTSkip("Requires iPad preview") }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        func open(_ tab: String) {
            safari.terminate(); safari.launch()
            safari.open(URL(string: previewURL + "?lesson=" + UUID().uuidString + "#" + tab)!)
            if safari.buttons["Explore the demo"].waitForExistence(timeout: 2) { safari.buttons["Explore the demo"].tap() }
        }
        func hideKeyboard() { if safari.buttons["Hide keyboard"].exists { safari.buttons["Hide keyboard"].tap() } }
        func input(_ label: String) -> XCUIElement { safari.textFields.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch }
        func area(_ label: String) -> XCUIElement { safari.textViews.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch }
        let eventName: String
        let marker: String
        let draftPreparation: String
        let preparation = area("Preparation")
        if let resume = ProcessInfo.processInfo.environment["CURLPLAN_WEB_LESSON_RESUME_NAME"] {
            eventName = resume; marker = resume.lowercased()
            open("spiels")
            let edit = safari.buttons["Edit event: " + eventName]
            XCTAssertTrue(edit.waitForExistence(timeout: 5)); edit.tap()
            draftPreparation = try XCTUnwrap(preparation.value as? String)
            XCTAssertEqual(draftPreparation.lowercased(), "warm up draft")
            safari.webViews.firstMatch.buttons["Close"].tap()
        } else {
            open("spiels")
            XCTAssertTrue(safari.buttons["Add event"].waitForExistence(timeout: 8)); safari.buttons["Add event"].tap()
            let name = input("Name")
            XCTAssertTrue(name.waitForExistence(timeout: 4))
            guard (name.value as? String ?? "").isEmpty else { throw XCTSkip("Preserve existing event draft") }
            marker = "lesson" + String((0..<5).map { _ in "abcdefghijklmnopqrstuvwxyz".randomElement()! })
            name.tap(); tapSafariLetters(marker, into: name, in: safari); hideKeyboard()
            eventName = try XCTUnwrap(name.value as? String)
            input("Location").tap(); tapSafariLetters("club", into: input("Location"), in: safari); hideKeyboard()
            preparation.tap(); tapSafariLetters("warm up", into: preparation, in: safari); hideKeyboard()
            let savedPreparation = try XCTUnwrap(preparation.value as? String)
            safari.buttons["Save event"].tap()
            if safari.alerts.firstMatch.waitForExistence(timeout: 1) { safari.buttons["OK"].tap() }
            let edit = safari.buttons["Edit event: " + eventName]
            XCTAssertTrue(edit.waitForExistence(timeout: 5))
            edit.tap()
            XCTAssertEqual(preparation.value as? String, savedPreparation)
            preparation.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
            tapSafariLetters(" draft", into: preparation, in: safari, prefix: savedPreparation); hideKeyboard()
            draftPreparation = try XCTUnwrap(preparation.value as? String)
            safari.webViews.firstMatch.buttons["Close"].tap()
        }
        let edit = safari.buttons["Edit event: " + eventName]
        open("locker")
        let lesson: String
        let existingLesson = safari.staticTexts[eventName + " balanced finish"]
        if ProcessInfo.processInfo.environment["CURLPLAN_WEB_LESSON_RESUME_NAME"] != nil && existingLesson.exists {
            lesson = eventName + " balanced finish"
        } else {
            XCTAssertTrue(safari.buttons["New post"].waitForExistence(timeout: 5)); safari.buttons["New post"].tap()
            let body = safari.textViews.firstMatch
            XCTAssertTrue(body.waitForExistence(timeout: 4))
            guard (body.value as? String ?? "").isEmpty || (body.value as? String ?? "").contains("Share a thought") else { throw XCTSkip("Preserve existing note draft") }
            body.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.15)).tap()
            XCTAssertTrue(safari.keys.matching(NSPredicate(format: "label ==[c] %@", "l")).firstMatch.waitForExistence(timeout: 3))
            let focusProof = XCTAttachment(screenshot: safari.screenshot())
            focusProof.name = "A5-web-note-focus"; focusProof.lifetime = .keepAlways; add(focusProof)
            tapSafariLetters(marker + " balanced finish", into: body, in: safari); hideKeyboard()
            lesson = try XCTUnwrap(body.value as? String)
            safari.buttons["Post"].firstMatch.tap()
        }
        XCTAssertTrue(safari.staticTexts[lesson].waitForExistence(timeout: 5))
        safari.buttons["Use in game preparation"].firstMatch.tap()
        XCTAssertTrue(safari.staticTexts["Game preparation"].waitForExistence(timeout: 5))
        let choice = safari.otherElements.matching(NSPredicate(format: "label ==[c] %@ AND value == %@", "Upcoming game", "Choose a game")).firstMatch
        XCTAssertTrue(choice.exists); XCTAssertGreaterThanOrEqual(choice.frame.height, 44); choice.tap()
        let pickerProof = XCTAttachment(screenshot: safari.screenshot())
        pickerProof.name = "A5-web-game-picker"; pickerProof.lifetime = .keepAlways; add(pickerProof)
        let option = safari.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] %@", eventName + " ·")).firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 3)); option.tap()
        safari.buttons["Add lesson to preparation"].tap()
        XCTAssertTrue(safari.staticTexts["Lesson added to game preparation"].waitForExistence(timeout: 5))
        open("spiels"); XCTAssertTrue(edit.waitForExistence(timeout: 5)); edit.tap()
        let expected = draftPreparation + "\n\nLesson for this game: " + lesson
        XCTAssertEqual(preparation.value as? String, expected, "Transfer must preserve the event's unsaved preparation draft")
        safari.buttons["Save event"].tap()
        if safari.alerts.firstMatch.waitForExistence(timeout: 1) { safari.buttons["OK"].tap() }
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        open("spiels"); edit.tap()
        XCTAssertEqual(preparation.value as? String, expected, "Saved lesson and original draft must survive restart")
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A5-A20-web-lesson-preparation"; proof.lifetime = .keepAlways; add(proof)
        safari.webViews.firstMatch.buttons["Close"].tap()
        safari.buttons["Delete event: " + eventName].tap(); safari.buttons["OK"].tap()
        XCTAssertFalse(edit.exists)
        open("locker")
        XCTAssertTrue(safari.staticTexts[lesson].waitForExistence(timeout: 5))
        safari.buttons["Post actions"].firstMatch.tap(); safari.buttons["Delete post"].tap(); safari.buttons["OK"].tap()
        XCTAssertFalse(safari.staticTexts[lesson].exists)
    }

    func testWebVisitDateAndDraftRecovery() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else { throw XCTSkip("Requires iPad preview") }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        func restart() {
            safari.terminate(); safari.launch()
            safari.open(URL(string: previewURL + "?visit=" + UUID().uuidString + "#stop/kelowna")!)
            if safari.buttons["Explore the demo"].waitForExistence(timeout: 2) { safari.buttons["Explore the demo"].tap() }
            XCTAssertTrue(safari.buttons["Log visit"].waitForExistence(timeout: 10))
        }
        restart(); safari.buttons["Log visit"].tap()
        let date = safari.textFields.matching(NSPredicate(format: "label ==[c] %@", "Date")).firstMatch
        let note = safari.textViews.matching(NSPredicate(format: "label ==[c] %@", "Note (optional)")).firstMatch
        let existing = note.value as? String ?? ""
        guard existing.isEmpty || existing.contains("Draw weight was up") else { throw XCTSkip("Preserve existing visit draft") }
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let expectedDate = formatter.string(from: Date())
        XCTAssertEqual(date.value as? String, expectedDate)
        let marker = "visitaudit" + String((0..<6).map { _ in "abcdefghijklmnopqrstuvwxyz".randomElement()! })
        note.tap(); tapSafariLetters(marker, into: note, in: safari)
        let savedNote = try XCTUnwrap(note.value as? String)
        if safari.buttons["Hide keyboard"].exists { safari.buttons["Hide keyboard"].tap() }
        safari.webViews.firstMatch.buttons["Close"].tap()
        restart(); safari.buttons["Log visit"].tap()
        XCTAssertEqual(date.value as? String, expectedDate)
        XCTAssertEqual(note.value as? String, savedNote)
        safari.buttons["Save visit"].tap()
        XCTAssertTrue(safari.staticTexts[savedNote].waitForExistence(timeout: 5))
        restart()
        XCTAssertTrue(safari.staticTexts[savedNote].waitForExistence(timeout: 5))
        XCTAssertTrue(safari.staticTexts[expectedDate].exists)
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A1-web-visit-relaunch"; proof.lifetime = .keepAlways; add(proof)
        safari.buttons["Log visit"].tap()
        let empty = note.value as? String ?? ""
        XCTAssertTrue(empty.isEmpty || empty.contains("Draw weight was up"))
        safari.webViews.firstMatch.buttons["Close"].tap()
    }

    func testWebEventPlanningRecoveryAndCorrection() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else { throw XCTSkip("Requires iPad preview") }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        func restart() {
            safari.terminate(); safari.launch()
            safari.open(URL(string: previewURL + "?events=" + UUID().uuidString + "#spiels")!)
            if safari.buttons["Explore the demo"].waitForExistence(timeout: 2) { safari.buttons["Explore the demo"].tap() }
            XCTAssertTrue(safari.buttons["Add event"].waitForExistence(timeout: 10))
        }
        func textField(_ label: String) -> XCUIElement { safari.textFields.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch }
        func textArea(_ label: String) -> XCUIElement { safari.textViews.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch }
        func hideKeyboard() { if safari.buttons["Hide keyboard"].exists { safari.buttons["Hide keyboard"].tap() } }
        func planning() { safari.descendants(matching: .any)["Event details and trip planning"].firstMatch.tap() }
        let labels = ["Format", "Entry requirements", "Organizer", "Draw schedule", "Travel", "Accommodation", "Team arrangements"]
        let values = ["eight", "confirm", "host", "friday", "carpool", "rooms", "four"]
        var entered: [String: String] = [:]
        let eventName: String
        if let resume = ProcessInfo.processInfo.environment["CURLPLAN_WEB_EVENT_RESUME_NAME"] {
            eventName = resume
            restart(); safari.buttons["Edit event: " + eventName].tap(); planning()
            XCTAssertEqual(textField("Name").value as? String, eventName)
            for (label, expected) in zip(labels, values) {
                let actual = try XCTUnwrap(textArea(label).value as? String)
                XCTAssertEqual(actual.lowercased(), expected)
                entered[label] = actual
            }
            safari.webViews.firstMatch.buttons["Close"].tap()
        } else {
            restart(); safari.buttons["Add event"].tap()
            let name = textField("Name")
            XCTAssertTrue(name.waitForExistence(timeout: 3))
            guard (name.value as? String ?? "").isEmpty else { throw XCTSkip("Preserve event draft") }
            let marker = "event" + String((0..<4).map { _ in "abcdefghijklmnopqrstuvwxyz".randomElement()! })
            name.tap(); tapSafariLetters(marker, into: name, in: safari); hideKeyboard()
            eventName = try XCTUnwrap(name.value as? String)
            let location = textField("Location")
            location.tap(); tapSafariLetters("club", into: location, in: safari); hideKeyboard()
            planning()
            for (label, value) in zip(labels, values) {
                let field = textArea(label)
                field.tap(); tapSafariLetters(value, into: field, in: safari); hideKeyboard()
                entered[label] = try XCTUnwrap(field.value as? String)
            }
            safari.webViews.firstMatch.buttons["Close"].tap()
            restart(); safari.buttons["Add event"].tap(); planning()
            XCTAssertEqual(name.value as? String, eventName)
            for label in labels { XCTAssertEqual(textArea(label).value as? String, entered[label]) }
            safari.buttons["Save event"].tap()
            let edit = safari.buttons["Edit event: " + eventName]
            XCTAssertTrue(edit.waitForExistence(timeout: 5))
        }
        let edit = safari.buttons["Edit event: " + eventName]
        restart()
        let detail = safari.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Event details: " + eventName)).firstMatch
        XCTAssertGreaterThanOrEqual(detail.frame.height, 44)
        detail.tap()
        for value in entered.values { XCTAssertTrue(safari.staticTexts[value].exists) }
        edit.tap(); planning()
        let organizer = textArea("Organizer")
        XCTAssertEqual(organizer.value as? String, entered["Organizer"])
        organizer.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
        tapSafariLetters(" updated", into: organizer, in: safari, prefix: entered["Organizer"]!)
        hideKeyboard(); safari.buttons["Save event"].tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        restart(); detail.tap()
        XCTAssertTrue(safari.staticTexts[entered["Organizer"]! + " updated"].exists)
        for label in labels where label != "Organizer" { XCTAssertTrue(safari.staticTexts[entered[label]!].exists) }
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A13-A14-web-event-planning"; proof.lifetime = .keepAlways; add(proof)
        let remove = safari.buttons["Delete event: " + eventName]
        remove.tap(); safari.buttons["Cancel"].tap(); XCTAssertTrue(edit.exists)
        remove.tap(); safari.buttons["OK"].tap(); XCTAssertFalse(edit.exists)
        restart(); XCTAssertFalse(edit.exists)
    }

    func testWebReviewControlTargets() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else { throw XCTSkip("Requires iPad preview") }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        safari.open(URL(string: previewURL + "?controls=review#stop/kelowna")!)
        let writeReview = safari.buttons["Write a review"].exists ? safari.buttons["Write a review"] : safari.buttons["Edit your review"]
        XCTAssertTrue(writeReview.waitForExistence(timeout: 10)); writeReview.tap()
        let field = safari.textViews.firstMatch
        let value = field.value as? String ?? ""
        guard value.isEmpty || value.contains("Great ice, friendly club") else { throw XCTSkip("Preserve existing review draft") }
        for name in ["Save review", "Discard draft"] {
            XCTAssertGreaterThanOrEqual(safari.buttons[name].frame.height, 44)
            XCTAssertTrue(safari.buttons[name].isHittable)
        }
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A22-web-review-controls"; proof.lifetime = .keepAlways; add(proof)
        safari.buttons["Discard draft"].tap(); safari.buttons["Cancel"].tap()
        XCTAssertTrue(safari.buttons["Save review"].exists)
        safari.buttons["Discard draft"].tap(); safari.buttons["OK"].tap()
        XCTAssertFalse(field.exists)
    }

    func testWebClubReviewCorrectionAndRecovery() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else {
            throw XCTSkip("Requires a physical iPad Safari preview URL")
        }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        func restart() {
            safari.terminate(); safari.launch()
            safari.open(URL(string: previewURL + "?review=" + UUID().uuidString + "#stop/kelowna")!)
            let cta = safari.buttons["Write a review"].exists ? safari.buttons["Write a review"] : safari.buttons["Edit your review"]
            XCTAssertTrue(cta.waitForExistence(timeout: 10))
        }
        func rating(_ n: Int) -> XCUIElement {
            safari.descendants(matching: .any)[String(n) + (n == 1 ? " star" : " stars")].firstMatch
        }
        func assertRating(_ n: Int) {
            for value in 1...5 {
                let selected = rating(value).isSelected || (rating(value).value as? String) == "1"
                XCTAssertEqual(selected, value == n, "Exactly one rating choice is selected")
            }
        }
        restart()
        // Remove only the exact owned review left by the interrupted cancellation check.
        if safari.staticTexts["Reviewjuuemg corrected"].exists {
            safari.buttons["Review actions"].firstMatch.tap(); safari.buttons["Edit review"].tap()
            XCTAssertEqual(safari.textViews.firstMatch.value as? String, "Reviewjuuemg corrected")
            safari.webViews.firstMatch.buttons["Close"].tap()
            safari.buttons["Review actions"].firstMatch.tap(); safari.buttons["Delete review"].tap()
            safari.buttons["OK"].tap(); restart()
            XCTAssertFalse(safari.staticTexts["Reviewjuuemg corrected"].exists)
        }
        (safari.buttons["Write a review"].exists ? safari.buttons["Write a review"] : safari.buttons["Edit your review"]).tap()
        let field = safari.textViews.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        let existing = field.value as? String ?? ""
        guard existing.isEmpty || existing.contains("Great ice, friendly club") || existing == "Reviewzkcinr" else { throw XCTSkip("Preserve existing review draft") }
        let marker = "review" + String((0..<6).map { _ in "abcdefghijklmnopqrstuvwxyz".randomElement()! })
        if existing != "Reviewzkcinr" { field.tap(); tapSafariLetters(marker, into: field, in: safari) }
        let original = try XCTUnwrap(field.value as? String)
        if safari.buttons["Hide keyboard"].exists { safari.buttons["Hide keyboard"].tap() }
        rating(3).tap(); assertRating(3)
        safari.webViews.firstMatch.buttons["Close"].tap()
        restart(); (safari.buttons["Write a review"].exists ? safari.buttons["Write a review"] : safari.buttons["Edit your review"]).tap()
        XCTAssertEqual(field.value as? String, original); assertRating(3)
        safari.buttons["Save review"].tap()
        XCTAssertTrue(safari.staticTexts[original].waitForExistence(timeout: 5), "Wait for save acknowledgement before terminating Safari")
        restart()
        let saved = safari.staticTexts[original]
        if !saved.isHittable { safari.webViews.firstMatch.swipeUp() }
        XCTAssertTrue(saved.exists)
        safari.buttons["Review actions"].firstMatch.tap(); safari.buttons["Edit review"].tap()
        XCTAssertEqual(field.value as? String, original); assertRating(3)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
        tapSafariLetters(" corrected", into: field, in: safari, prefix: original)
        if safari.buttons["Hide keyboard"].exists { safari.buttons["Hide keyboard"].tap() }
        rating(5).tap(); assertRating(5)
        safari.buttons["Save review"].tap()
        XCTAssertTrue(safari.staticTexts[original + " corrected"].waitForExistence(timeout: 5))
        restart()
        let corrected = safari.staticTexts[original + " corrected"]
        if !corrected.isHittable { safari.webViews.firstMatch.swipeUp() }
        XCTAssertTrue(corrected.exists); XCTAssertFalse(saved.exists)
        safari.buttons["Review actions"].firstMatch.tap(); safari.buttons["Edit review"].tap()
        XCTAssertEqual(field.value as? String, original + " corrected"); assertRating(5)
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A22-web-corrected-review"; proof.lifetime = .keepAlways; add(proof)
        safari.webViews.firstMatch.buttons["Close"].tap()
        safari.buttons["Review actions"].firstMatch.tap(); safari.buttons["Delete review"].tap()
        safari.buttons["Cancel"].tap()
        safari.webViews.firstMatch.buttons["Close"].tap()
        restart(); XCTAssertTrue(corrected.exists)
        safari.buttons["Review actions"].firstMatch.tap(); safari.buttons["Delete review"].tap()
        safari.buttons["OK"].tap()
        restart(); XCTAssertFalse(corrected.exists)
    }

    func testWebFollowPersistenceAndFeedFiltering() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else {
            throw XCTSkip("Requires a physical iPad Safari preview URL")
        }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        func restart() {
            safari.terminate(); safari.launch()
            safari.open(URL(string: previewURL + "?follow=" + UUID().uuidString)!)
        }
        func tab(_ title: String) -> XCUIElement {
            safari.buttons.matching(NSPredicate(format: "label ENDSWITH %@", title)).firstMatch
        }
        func control(_ name: String) -> XCUIElement { safari.descendants(matching: .any)[name].firstMatch }
        func profile() {
            XCTAssertTrue(tab("Roster").waitForExistence(timeout: 10)); tab("Roster").tap()
            if safari.buttons["Search roster"].exists { safari.buttons["Search roster"].tap() }
            let search = safari.textFields["Search your circle"]
            XCTAssertTrue(search.waitForExistence(timeout: 3))
            if (search.value as? String ?? "").lowercased() != "sam" {
                tapSafariLetters("sam", into: search, in: safari)
            }
            if safari.buttons["Hide keyboard"].exists { safari.buttons["Hide keyboard"].tap() }
            safari.buttons["View Sam Reid profile"].tap()
            XCTAssertTrue(safari.webViews.firstMatch.buttons["Back"].waitForExistence(timeout: 3))
        }
        func feedSearch() {
            tab("Locker").tap()
            if safari.buttons["Search feed"].exists { safari.buttons["Search feed"].tap() }
            let search = safari.textFields["Search the feed"]
            if (search.value as? String ?? "").lowercased() != "sam" {
                tapSafariLetters("sam", into: search, in: safari)
            }
            if safari.buttons["Hide keyboard"].exists { safari.buttons["Hide keyboard"].tap() }
        }
        restart()
        let demo = safari.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'demo'")).firstMatch
        if demo.waitForExistence(timeout: 3) { demo.tap() }
        profile()
        // Optional original state is supplied only when resuming an interrupted audit.
        let restore = ProcessInfo.processInfo.environment["CURLPLAN_WEB_FOLLOW_RESTORE"]
        let originallyFollowing = restore.map { $0 == "true" } ?? control("Unfollow Sam Reid").exists
        XCTAssertTrue(control("Unfollow Sam Reid").exists || control("Follow Sam Reid").exists)
        if control("Follow Sam Reid").exists { control("Follow Sam Reid").tap() }
        safari.webViews.firstMatch.buttons["Back"].tap()
        XCTAssertTrue(control("Unfollow Sam Reid").exists, "Roster agrees with profile")
        restart(); profile()
        XCTAssertTrue(control("Unfollow Sam Reid").exists)
        safari.webViews.firstMatch.buttons["Back"].tap(); feedSearch()
        let post = safari.staticTexts["Took the A-final at Kelowna. Ice was lightning all weekend. 🥌"]
        XCTAssertTrue(post.exists)
        profile(); control("Unfollow Sam Reid").tap()
        safari.webViews.firstMatch.buttons["Back"].tap(); XCTAssertTrue(control("Follow Sam Reid").exists)
        restart(); profile(); XCTAssertTrue(control("Follow Sam Reid").exists)
        safari.webViews.firstMatch.buttons["Back"].tap(); feedSearch()
        XCTAssertFalse(post.exists, "Unfollowed author's post is absent from Following")
        control("Discover").tap(); XCTAssertTrue(post.exists, "Discover retains the sample post")
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A24-web-unfollow-discover"; proof.lifetime = .keepAlways; add(proof)
        profile()
        if originallyFollowing { control("Follow Sam Reid").tap() }
        restart(); profile()
        XCTAssertEqual(control("Unfollow Sam Reid").exists, originallyFollowing)
        safari.webViews.firstMatch.buttons["Back"].tap()
    }

    func testWebEventReadabilityBothThemes() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else {
            throw XCTSkip("Requires a physical iPad Safari preview URL")
        }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        for theme in ["ice", "arena"] {
            safari.open(URL(string: previewURL + "?theme=" + theme)!)
            let tab = safari.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "Spiels")).firstMatch
            XCTAssertTrue(tab.waitForExistence(timeout: 10)); tab.tap()
            XCTAssertTrue(safari.staticTexts["Attendance intent is saved on this device; it is not registration."].exists)
            let details = safari.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Event details: Brier Patch Open")).firstMatch
            XCTAssertTrue(details.exists); details.tap()
            XCTAssertTrue(safari.staticTexts["Personal notes; confirm details with the organizer."].exists)
            let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
            proof.name = "A3-web-readable-" + theme; proof.lifetime = .keepAlways; add(proof)
        }
        // URL-only theme overrides do not mutate the user's saved preference.
        safari.open(URL(string: previewURL)!)
    }

    func testWebAttendanceAndFeedNavigation() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else {
            throw XCTSkip("Requires a physical iPad Safari preview URL")
        }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        safari.open(URL(string: previewURL + "?attendance=" + UUID().uuidString)!)
        let demo = safari.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'demo'")).firstMatch
        if demo.waitForExistence(timeout: 3) { demo.tap() }
        func tab(_ title: String) -> XCUIElement {
            safari.buttons.matching(NSPredicate(format: "label ENDSWITH %@", title)).firstMatch
        }
        func selected(_ button: XCUIElement) -> Bool {
            button.isSelected || (button.value as? String) == "1"
        }
        XCTAssertTrue(tab("Locker").waitForExistence(timeout: 10)); tab("Locker").tap()
        safari.descendants(matching: .any)["Discover"].firstMatch.tap()
        XCTAssertTrue(selected(safari.descendants(matching: .any)["Discover"].firstMatch))
        XCTAssertFalse(selected(safari.descendants(matching: .any)["Following"].firstMatch))
        safari.descendants(matching: .any)["Following"].firstMatch.tap()
        XCTAssertTrue(selected(safari.descendants(matching: .any)["Following"].firstMatch))
        tab("Spiels").tap()
        let options = ["Going", "Considering", "Not going"]
        func intent(_ option: String) -> XCUIElement { safari.descendants(matching: .any)[option + ": Brier Patch Open"].firstMatch }
        XCTAssertTrue(intent("Going").waitForExistence(timeout: 5))
        let original = try XCTUnwrap(options.first { selected(intent($0)) }, "Read original attendance before changing it")
        for option in options {
            intent(option).tap()
            XCTAssertTrue(selected(intent(option)))
            safari.terminate(); safari.launch()
            safari.open(URL(string: previewURL + "?attendance=" + UUID().uuidString)!)
            XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 10)); tab("Spiels").tap()
            XCTAssertTrue(selected(intent(option)), "Attendance intent must survive Safari restart")
            for other in options where other != option { XCTAssertFalse(selected(intent(other))) }
            tab("Locker").tap()
            let action = option == "Going" ? "Mark not going locally: Brier Patch Open" : "Mark going locally: Brier Patch Open"
            XCTAssertTrue(safari.buttons[action].exists, "Feed reflects saved event attendance")
            tab("Spiels").tap()
        }
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A3-web-attendance-reload"; proof.lifetime = .keepAlways; add(proof)
        tab("Locker").tap()
        safari.buttons["Mark going locally: Brier Patch Open"].tap()
        tab("Spiels").tap(); XCTAssertTrue(selected(intent("Going")))
        tab("Locker").tap()
        safari.buttons["Mark not going locally: Brier Patch Open"].tap()
        tab("Spiels").tap(); XCTAssertTrue(selected(intent("Not going")))
        intent(original).tap()
        safari.terminate(); safari.launch()
        safari.open(URL(string: previewURL + "?attendance=" + UUID().uuidString)!)
        XCTAssertTrue(tab("Spiels").waitForExistence(timeout: 10)); tab("Spiels").tap()
        XCTAssertTrue(selected(intent(original)), "Restore original attendance")
    }

    func testWebPostRecoveryOnPreparedIPad() throws {
        guard let previewURL = ProcessInfo.processInfo.environment["CURLPLAN_WEB_AUDIT_URL"] else {
            throw XCTSkip("Requires a physical iPad Safari preview URL")
        }
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        safari.activate()
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .landscapeRight }
        if safari.textViews["Discard this draft? Published records stay unchanged."].exists { safari.buttons["OK"].tap() }
        safari.buttons["NewTabButton"].tap()
        safari.buttons["Address"].tap()
        let address = safari.textFields.firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 4))
        address.tap(); address.typeText(previewURL + "\n")
        let demo = safari.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'demo'")).firstMatch
        if demo.waitForExistence(timeout: 3) { demo.tap() }
        let locker = safari.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "Locker")).firstMatch
        XCTAssertTrue(locker.waitForExistence(timeout: 10))
        func reloadLocker() {
            safari.terminate(); safari.launch()
            safari.open(URL(string: previewURL + "?audit=" + UUID().uuidString)!)
            XCTAssertTrue(locker.waitForExistence(timeout: 10)); locker.tap()
        }
        locker.tap()
        // Recover only the uniquely identified post left by the interrupted audit.
        if safari.staticTexts["Webfixsbpkwe"].exists && safari.buttons.matching(identifier: "Post actions").count == 1 {
            safari.buttons["Post actions"].tap(); safari.buttons["Delete post"].tap()
            safari.buttons["OK"].tap()
            XCTAssertFalse(safari.staticTexts["Webfixsbpkwe"].exists)
        }
        safari.buttons["New post"].tap()
        let body = safari.textViews.firstMatch
        XCTAssertTrue(body.waitForExistence(timeout: 4))
        if body.value as? String == "WEBFIX " {
            safari.buttons["Discard draft"].tap(); safari.buttons["OK"].tap()
            safari.buttons["New post"].tap()
        }
        guard (body.value as? String ?? "").isEmpty || (body.value as? String ?? "").contains("Share a thought") else {
            throw XCTSkip("Preserve existing web draft")
        }
        let marker = "webfix" + String((0..<6).map { _ in "abcdefghijklmnopqrstuvwxyz".randomElement()! })
        body.tap()
        tapSafariLetters(marker, into: body, in: safari)
        let original = try XCTUnwrap(body.value as? String)
        XCTAssertEqual(original.lowercased(), marker)
        let hide = safari.buttons["Hide keyboard"].firstMatch
        if hide.exists { hide.tap() }
        safari.buttons["Close"].firstMatch.tap()
        reloadLocker()
        safari.buttons["New post"].tap()
        XCTAssertEqual(body.value as? String, original)
        safari.buttons["Post"].firstMatch.tap()
        XCTAssertTrue(safari.staticTexts[original].waitForExistence(timeout: 5))
        safari.buttons["Post actions"].firstMatch.tap(); safari.buttons["Edit post"].tap()
        XCTAssertEqual(body.value as? String, original)
        body.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
        tapSafariLetters(" corrected", into: body, in: safari, prefix: original)
        if hide.exists { hide.tap() }
        safari.buttons["Save changes"].tap()
        XCTAssertTrue(safari.staticTexts[original + " corrected"].waitForExistence(timeout: 5))
        reloadLocker()
        safari.buttons["Search feed"].tap()
        let search = safari.textFields["Search the feed"]
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        tapSafariLetters(marker, into: search, in: safari)
        if hide.exists { hide.tap() }
        XCTAssertTrue(safari.staticTexts[original + " corrected"].waitForExistence(timeout: 5))
        XCTAssertFalse(safari.staticTexts[original].exists)
        let proof = XCTAttachment(screenshot: safari.webViews.firstMatch.screenshot())
        proof.name = "A2-web-corrected-note"; proof.lifetime = .keepAlways; add(proof)
        safari.buttons["Post actions"].firstMatch.tap(); safari.buttons["Delete post"].tap()
        XCTAssertTrue(safari.buttons["OK"].waitForExistence(timeout: 3))
        safari.buttons["OK"].tap()
        XCTAssertFalse(safari.staticTexts[original + " corrected"].exists)
        safari.buttons["Close search"].tap()
        XCTAssertFalse(search.exists)
        reloadLocker()
        XCTAssertFalse(safari.staticTexts[original + " corrected"].exists)
        safari.buttons["New post"].tap()
        XCTAssertTrue((body.value as? String ?? "").isEmpty || (body.value as? String ?? "").contains("Share a thought"))
        safari.buttons["Close"].firstMatch.tap()
    }

    // Physical Safari can drop synthetic typeText events. Tap the visible keys and
    // check every delivered character; do not replace input through JavaScript.
    private func tapSafariLetters(_ text: String, into field: XCUIElement, in safari: XCUIApplication, prefix: String = "") {
        var expected = prefix
        for character in text {
            let label = character == " " ? "space" : String(character)
            let key = safari.keys.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
            XCTAssertTrue(key.exists, "Visible keyboard key is required")
            key.tap()
            expected.append(character)
            expectation(for: NSPredicate(format: "value ==[c] %@", expected), evaluatedWith: field)
            waitForExpectations(timeout: 3)
        }
    }

    private func hideAuditKeyboard() {
        let hide = app.buttons["Hide keyboard"].firstMatch
        if hide.waitForExistence(timeout: 1) { hide.tap() }
    }

    func testDemoTabsDetailsAndRelaunch() {
        let enter = app.buttons["curlplan.demo.enter"]
        if !enter.waitForExistence(timeout: 3) {
            // Repeat on an installed demo without deleting its saved data.
            XCTAssertTrue(tab("Passport").waitForExistence(timeout: 10))
            tab("Passport").tap()
            if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].firstMatch.tap() }
            app.buttons["Open settings"].tap()
            confirmSignOut()
        }
        XCTAssertTrue(enter.waitForExistence(timeout: 10), "Signed-out launch must show the demo gate")
        capture("demo-gate")
        enter.tap()

        let passport = tab("Passport")
        XCTAssertTrue(passport.waitForExistence(timeout: 10), "Passport tab must be reachable")
        XCTAssertTrue(app.buttons["curlplan.stop.kelowna"].exists)
        XCTAssertFalse(app.staticTexts["Locker Room"].exists, "Inactive tab content must not be exposed")
        capture("passport")

        tapAfterScrolling(app.buttons["curlplan.stop.kelowna"], name: "Kelowna stop")
        XCTAssertTrue(app.buttons["curlplan.detail.back"].waitForExistence(timeout: 5))
        scrollUntilHittable(app.staticTexts["ICE READ"], name: "Ice read")
        capture("stop-detail")
        openTab("locker", title: "Locker Room")
        tab("Passport").tap()
        XCTAssertTrue(app.buttons["curlplan.detail.back"].waitForExistence(timeout: 5),
                      "Stop detail must survive switching tabs")
        app.buttons["curlplan.detail.back"].tap()
        XCTAssertTrue(app.buttons["curlplan.stop.kelowna"].waitForExistence(timeout: 5))

        openTab("spiels", title: "Spiels")
        openTab("roster", title: "Roster")

        let curler = app.buttons["curlplan.curler.sam"]
        XCTAssertTrue(curler.waitForExistence(timeout: 5))
        tapAfterScrolling(curler, name: "Sam Reid profile")
        XCTAssertTrue(app.staticTexts["Sam Reid"].waitForExistence(timeout: 5))
        let follow = app.buttons["curlplan.profile.follow"]
        XCTAssertTrue(follow.waitForExistence(timeout: 5))
        let before = follow.label
        tapAfterScrolling(follow, name: "Follow action")
        let after = follow.label
        XCTAssertNotEqual(before, after, "Follow state must change visibly")
        capture("curler-profile")
        app.buttons["curlplan.detail.back"].tap()
        XCTAssertTrue(app.buttons["curlplan.curler.sam"].waitForExistence(timeout: 5))

        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 10), "Demo session must survive relaunch")
        openTab("roster", title: "Roster")
        tapAfterScrolling(app.buttons["curlplan.curler.sam"], name: "Sam Reid profile after relaunch")
        XCTAssertEqual(app.buttons["curlplan.profile.follow"].label, after, "Follow state must survive relaunch")
        capture("relaunch-profile")
    }

    /// Six-step device-only onboarding, the home-ice club page tabs and the full season map.
    func testOnboardingHomeClubAndSeasonMap() {
        let start = app.buttons["curlplan.onboarding.start"]
        if !start.waitForExistence(timeout: 3) {
            XCTAssertTrue(tab("Passport").waitForExistence(timeout: 10))
            tab("Passport").tap()
            if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].firstMatch.tap() }
            app.buttons["Open settings"].tap()
            confirmSignOut()
        }
        XCTAssertTrue(start.waitForExistence(timeout: 10), "Signed-out launch must show onboarding")
        capture("onboarding-1-welcome")
        start.tap()

        let name = app.textFields["curlplan.onboarding.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(app.secureTextFields.count, 0, "Onboarding never asks for a password")
        replaceText(name, with: "Pat Lee\n")
        capture("onboarding-2-throw")
        tapAfterScrolling(app.buttons["Continue"], name: "Continue from position")

        chooseHomeClub(search: "rocket", clubID: "rocket-city-curling-club")
        capture("onboarding-3-home-ice")
        tapAfterScrolling(app.buttons["Make it home"], name: "Make it home")

        XCTAssertTrue(app.buttons["curlplan.onboarding.start.clean"].waitForExistence(timeout: 5))
        capture("onboarding-4-start")
        // Builds with an account backend default to "Start with an account"; this journey
        // keeps the season on the phone, so pick that explicitly.
        tapAfterScrolling(app.buttons["curlplan.onboarding.start.clean"], name: "This phone only")
        XCTAssertEqual(app.secureTextFields.count, 0, "The device-only path never asks for a password")
        tapAfterScrolling(app.buttons["Continue"], name: "Continue from start mode")

        XCTAssertTrue(app.buttons["Looks good"].waitForExistence(timeout: 5))
        capture("onboarding-5-look")
        tapAfterScrolling(app.buttons["Looks good"], name: "Looks good")

        let finish = app.buttons["curlplan.onboarding.finish"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        capture("onboarding-6-done")
        finish.tap()

        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 10), "Finishing onboarding opens the passport")
        let home = app.buttons["curlplan.home.rocket-city-curling-club"]
        XCTAssertTrue(home.waitForExistence(timeout: 5), "Home ice tile shows the chosen club")
        capture("local-passport")

        tapAfterScrolling(home, name: "Home ice tile")
        XCTAssertTrue(app.buttons["curlplan.club.tab.overview"].waitForExistence(timeout: 5))
        capture("club-overview")
        app.buttons["curlplan.club.tab.ice"].tap()
        XCTAssertTrue(app.staticTexts["FOUNDED"].waitForExistence(timeout: 5), "The Ice tab shows directory facts")
        capture("club-the-ice")
        app.buttons["curlplan.club.tab.community"].tap()
        XCTAssertTrue(app.buttons["curlplan.club.review"].waitForExistence(timeout: 5))
        capture("club-community")
        app.buttons["curlplan.detail.back"].firstMatch.tap()

        let openMap = app.buttons["curlplan.map.open.full"]
        XCTAssertTrue(openMap.waitForExistence(timeout: 5))
        tapAfterScrolling(openMap, name: "Open season map")
        XCTAssertTrue(app.buttons["curlplan.map.close"].waitForExistence(timeout: 10), "Full season map opens")
        capture("season-map")
        let pin = app.buttons["curlplan.map.pin.rocket-city-curling-club"]
        XCTAssertTrue(pin.waitForExistence(timeout: 10), "Home pin is on the map")
        pin.tap()
        XCTAssertTrue(app.buttons["curlplan.map.open"].waitForExistence(timeout: 5), "Pin opens the stop sheet")
        capture("season-map-stop-sheet")
        app.buttons["curlplan.map.filter.wins"].tap()
        capture("season-map-wins-filter")
        app.buttons["curlplan.map.filter.all"].tap()
        if !app.buttons["curlplan.map.open"].exists { pin.tap() }
        XCTAssertTrue(app.buttons["curlplan.map.open"].waitForExistence(timeout: 5))
        app.buttons["curlplan.map.open"].tap()
        XCTAssertTrue(app.buttons["curlplan.club.tab.overview"].waitForExistence(timeout: 10), "Open club leaves the map for the club page")

        // Any club in the directory is reachable, not only home ice: Find a club → search → club page.
        app.buttons["curlplan.detail.back"].firstMatch.tap()
        let find = app.buttons["curlplan.passport.findclub"]
        XCTAssertTrue(find.waitForExistence(timeout: 5))
        tapAfterScrolling(find, name: "Find a club")
        let mapSearch = app.textFields["curlplan.map.search"]
        XCTAssertTrue(mapSearch.waitForExistence(timeout: 10))
        mapSearch.tap()
        mapSearch.typeText("duluth")
        let duluth = app.buttons["curlplan.map.directory.duluth-curling-club"]
        XCTAssertTrue(duluth.waitForExistence(timeout: 5), "Map search falls through to the club directory")
        capture("season-map-directory-search")
        duluth.tap()
        XCTAssertTrue(app.buttons["curlplan.club.tab.overview"].waitForExistence(timeout: 10), "A directory club opens its club page")
    }

    /// Audit #9: club share includes name, city, a web fallback URL, and a SharePreview title.
    func testClubSharePayloadAndPreviewTitle() {
        app.terminate()
        app.launchEnvironment["CURLPLAN_ACCOUNT_BACKEND_URL"] = "off"
        app.launchArguments += ["-curlplan-account-backend-off"]
        app.launch()

        let enter = app.buttons["curlplan.demo.enter"]
        if enter.waitForExistence(timeout: 3) { enter.tap() }
        app.open(URL(string: "curlplan://stop/kelowna")!)
        let sampleShare = app.buttons["curlplan.club.share"]
        XCTAssertTrue(sampleShare.waitForExistence(timeout: 8), "Club page exposes the share control")
        XCTAssertEqual(sampleShare.label, "Share club link")
        let sampleValue = sampleShare.value as? String ?? ""
        XCTAssertTrue(sampleValue.contains("Kelowna Curling Club"), sampleValue)
        XCTAssertTrue(sampleValue.contains("BC"), sampleValue)
        XCTAssertTrue(sampleValue.contains("https://davehomeassist.github.io/curl-plan/#stop/kelowna"), sampleValue)
        XCTAssertFalse(sampleValue.contains("curlplan://"), sampleValue)

        app.open(URL(string: "curlplan://stop/eau-claire-curling-club")!)
        let directoryShare = app.buttons["curlplan.club.share"]
        XCTAssertTrue(directoryShare.waitForExistence(timeout: 8), "Directory club pages can be shared")
        let directoryValue = directoryShare.value as? String ?? ""
        XCTAssertTrue(directoryValue.contains("Eau Claire Curling Club"), directoryValue)
        XCTAssertTrue(directoryValue.contains("Eau Claire, WI"), directoryValue)
        XCTAssertTrue(directoryValue.contains("https://davehomeassist.github.io/curl-plan/#stop/eau-claire-curling-club"), directoryValue)
        XCTAssertTrue(directoryValue.contains("Eau Claire Curling Club · Eau Claire, WI"), directoryValue)
        capture("club-share-payload")
    }

    /// Audit #8: edit the onboarded profile from Settings, keep season data across a
    /// cancelled sign-out, and confirm the sheet is titled Settings.
    func testSettingsProfileEditAndSignOutConfirmation() throws {
        app.terminate()
        app.launchEnvironment["CURLPLAN_ACCOUNT_BACKEND_URL"] = "off"
        app.launchArguments = ["-curlplan-account-backend-off"]
        app.launch()
        XCUIDevice.shared.orientation = .portrait

        let start = app.buttons["curlplan.onboarding.start"]
        if !start.waitForExistence(timeout: 3) {
            XCTAssertTrue(tab("Passport").waitForExistence(timeout: 10))
            tab("Passport").tap()
            if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].firstMatch.tap() }
            app.buttons["Open settings"].tap()
            confirmSignOut()
        }
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        let name = app.textFields["curlplan.onboarding.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        replaceText(name, with: "Pat Lee\n")
        tapAfterScrolling(app.buttons["Continue"], name: "Continue from position")
        chooseHomeClub(search: "rocket", clubID: "rocket-city-curling-club")
        tapAfterScrolling(app.buttons["Make it home"], name: "Make it home")
        tapAfterScrolling(app.buttons["curlplan.onboarding.start.clean"], name: "This phone only")
        tapAfterScrolling(app.buttons["Continue"], name: "Continue from start mode")
        tapAfterScrolling(app.buttons["Looks good"], name: "Looks good")
        app.buttons["curlplan.onboarding.finish"].tap()
        XCTAssertTrue(app.buttons["curlplan.home.rocket-city-curling-club"].waitForExistence(timeout: 10))

        app.buttons["Open settings"].tap()
        XCTAssertTrue(app.staticTexts["curlplan.settings.title"].waitForExistence(timeout: 5)
                      || app.staticTexts["Settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Appearance"].exists)
        tapAfterScrolling(app.buttons["curlplan.profile.edit"], name: "Edit profile")
        let profileName = app.textFields["curlplan.profile.name"]
        XCTAssertTrue(profileName.waitForExistence(timeout: 5))
        profileName.tap()
        profileName.press(forDuration: 1.0)
        if app.menuItems["Select All"].waitForExistence(timeout: 2) { app.menuItems["Select All"].tap() }
        profileName.typeText("Sam Ortiz")
        app.buttons["curlplan.profile.role.lead"].tap()
        let clubSearch = app.textFields["curlplan.profile.search"]
        clubSearch.tap()
        clubSearch.press(forDuration: 1.0)
        if app.menuItems["Select All"].waitForExistence(timeout: 2) { app.menuItems["Select All"].tap() }
        clubSearch.typeText("duluth")
        let duluth = app.buttons["curlplan.profile.club.duluth-curling-club"]
        XCTAssertTrue(duluth.waitForExistence(timeout: 5))
        duluth.tap()
        app.buttons["curlplan.profile.save"].tap()
        XCTAssertTrue(app.buttons["Close settings"].waitForExistence(timeout: 5))
        app.buttons["Close settings"].tap()
        XCTAssertTrue(app.buttons["curlplan.home.duluth-curling-club"].waitForExistence(timeout: 8),
                      "Passport home ice follows the edited profile")

        app.terminate(); app.launch()
        XCTAssertTrue(app.buttons["curlplan.home.duluth-curling-club"].waitForExistence(timeout: 10),
                      "Edited profile survives relaunch")

        app.buttons["Open settings"].tap()
        app.buttons["Sign out"].tap()
        XCTAssertTrue(app.alerts["Sign out?"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Your local season data remains on this device."].exists)
        app.alerts["Sign out?"].buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Close settings"].waitForExistence(timeout: 5), "Cancel keeps the session open")
        confirmSignOut()
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        start.tap()
        let resumed = app.textFields["curlplan.onboarding.name"]
        XCTAssertTrue(resumed.waitForExistence(timeout: 5))
        XCTAssertEqual(resumed.value as? String, "Sam Ortiz", "Sign-out keeps the edited profile for the next setup")
    }

    /// Audit #6: 0-game win dash, single-club headline, US miles, city subtitles.
    func testPassportStatsPolishZeroGamesMilesAndCitySubtitles() throws {
        launchWithoutAccounts()
        let start = app.buttons["curlplan.onboarding.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10), "Signed-out launch must show onboarding")
        start.tap()

        let name = app.textFields["curlplan.onboarding.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        replaceText(name, with: "Pat Lee\n")
        tapAfterScrolling(app.buttons["Continue"], name: "Continue from position")

        chooseHomeClub(search: "eau claire", clubID: "eau-claire-curling-club")
        tapAfterScrolling(app.buttons["Make it home"], name: "Make it home")

        XCTAssertTrue(app.buttons["curlplan.onboarding.start.clean"].waitForExistence(timeout: 5))
        tapAfterScrolling(app.buttons["curlplan.onboarding.start.clean"], name: "This phone only")
        tapAfterScrolling(app.buttons["Continue"], name: "Continue from start mode")
        tapAfterScrolling(app.buttons["Looks good"], name: "Looks good")
        app.buttons["curlplan.onboarding.finish"].tap()

        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 10))
        let win = app.descendants(matching: .any)["curlplan.stats.win"]
        XCTAssertTrue(win.waitForExistence(timeout: 5))
        XCTAssertEqual(win.value as? String, "—", "Zero logged games must not show 0% WIN")
        XCTAssertFalse(app.staticTexts["0%"].exists)
        let hero = app.descendants(matching: .any)["curlplan.passport.hero"]
        XCTAssertTrue(hero.waitForExistence(timeout: 5))
        XCTAssertTrue((hero.label).contains("this season"), "Empty season uses early-season headline")
        XCTAssertFalse(hero.label.contains("coast to coast"))

        tapAfterScrolling(app.buttons["curlplan.home.eau-claire-curling-club"], name: "Home ice tile")
        XCTAssertTrue(app.buttons["Log visit"].waitForExistence(timeout: 5))
        app.buttons["Log visit"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 5))
        app.buttons["Save"].tap()
        app.buttons["curlplan.detail.back"].firstMatch.tap()

        XCTAssertTrue(hero.waitForExistence(timeout: 5))
        XCTAssertTrue(hero.label.contains("first club"), "One logged club drops coast-to-coast copy")
        XCTAssertFalse(hero.label.contains("coast to coast"))
        XCTAssertTrue(app.staticTexts["WI · Eau Claire"].waitForExistence(timeout: 5),
                      "Visit subtitle shows the city, not the repeated club name")
        XCTAssertFalse(app.staticTexts["WI · Eau Claire Curling Club"].exists)

        tapAfterScrolling(app.buttons["curlplan.map.open.full"], name: "Open season map")
        XCTAssertTrue(app.buttons["curlplan.map.close"].waitForExistence(timeout: 10))
        let distance = app.descendants(matching: .any)["curlplan.map.distance"]
        XCTAssertTrue(distance.waitForExistence(timeout: 5), "US home club shows a distance stat")
        let distanceText = [distance.label, distance.value as? String ?? ""].joined(separator: " ")
        XCTAssertTrue(distanceText.contains("MI"), "US home club shows miles, got \(distanceText)")
        XCTAssertFalse(distanceText.contains("KM"))
        let pin = app.buttons["curlplan.map.pin.eau-claire-curling-club"]
        XCTAssertTrue(pin.waitForExistence(timeout: 10))
        pin.tap()
        let place = app.descendants(matching: .any)["curlplan.map.stop.place"]
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        XCTAssertEqual(place.label, "EAU CLAIRE, WI")
        XCTAssertFalse(place.label.contains("CURLING CLUB"))

        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "Q007-passport-stats-polish"; proof.lifetime = .keepAlways; add(proof)
    }

    /// Audit #7: every demo screen says DEMO, and the Passport and map show the same totals.
    func testDemoBadgeAndMatchingTotals() {
        launchWithoutAccounts()
        enterDemo()
        let badge = app.staticTexts["curlplan.demo.badge"]
        XCTAssertTrue(badge.waitForExistence(timeout: 8), "Passport is marked as demo")
        func number(_ id: String) -> String {
            let cell = app.descendants(matching: .any)[id].firstMatch
            XCTAssertTrue(cell.waitForExistence(timeout: 5), id)
            return [cell.value as? String ?? "", cell.label].joined(separator: " ").filter(\.isNumber)
        }
        let passportClubs = number("curlplan.stats.clubs")
        XCTAssertFalse(["", "0"].contains(passportClubs), "The demo Passport shows the sample season")
        XCTAssertNotEqual(number("curlplan.stats.games"), "0")
        XCTAssertTrue(app.staticTexts[passportClubs + " CLUBS · SAMPLE SEASON"].exists, "The map card uses the same total")
        capture("q008-demo-passport")
        for (id, title) in [("locker", "Locker Room"), ("spiels", "Spiels"), ("roster", "Roster")] {
            openTab(id, title: title)
            XCTAssertTrue(badge.waitForExistence(timeout: 5), title + " is marked as demo")
        }
        tab("Passport").tap()
        tapAfterScrolling(app.buttons["curlplan.map.open.full"], name: "Open season map")
        XCTAssertEqual(number("curlplan.map.clubs"), passportClubs, "Passport and map agree")
        capture("q008-demo-map")
    }

    /// Audit #10: pins start clear of the controls, empty filters say why, Timeline steps what is shown.
    func testSeasonMapFitEmptyStatesAndTimeline() {
        launchWithoutAccounts()
        enterDemo()
        tapAfterScrolling(app.buttons["curlplan.map.open.full"], name: "Open season map")
        XCTAssertTrue(app.buttons["curlplan.map.close"].waitForExistence(timeout: 10))
        let pins = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.map.pin."))
        XCTAssertTrue(pins.firstMatch.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1.5)   // the first fit settles
        capture("q011-first-fit")
        let route = app.buttons["curlplan.map.route"], timeline = app.buttons["curlplan.map.timeline"]
        let chips = app.buttons["curlplan.map.filter.all"], meta = app.staticTexts["curlplan.map.meta"]
        let screen = app.windows.firstMatch.frame
        XCTAssertTrue(screen.contains(app.buttons["curlplan.map.close"].frame), "The back button stays on screen at any text size")
        XCTAssertGreaterThanOrEqual(pins.count, 5)
        for i in 0..<pins.count {
            let pin = pins.element(boundBy: i), f = pin.frame.insetBy(dx: 10, dy: 10)
            XCTAssertTrue(screen.contains(f), "\(pin.identifier) is on screen")
            XCTAssertGreaterThan(f.minY, chips.frame.maxY, "\(pin.identifier) is below the filters")
            XCTAssertLessThan(f.maxY, timeline.frame.minY, "\(pin.identifier) is above the sheet")
            for control in [app.buttons["Zoom in"], app.buttons["Zoom out"], app.buttons["Center on home ice"], route] {
                XCTAssertFalse(f.intersects(control.frame), "\(pin.identifier) is clear of \(control.label)")
            }
        }

        // Wins: one stop, so nothing to step through.
        app.buttons["curlplan.map.filter.wins"].tap()
        XCTAssertTrue(meta.label.hasPrefix("SHOWING 1 OF"), meta.label)
        XCTAssertFalse(timeline.exists, "One stop is not a timeline")
        capture("q011-wins")

        // People: Timeline steps only the stops that are shown, then wraps.
        app.buttons["curlplan.map.filter.people"].tap()
        XCTAssertTrue(timeline.waitForExistence(timeout: 3)); timeline.tap()
        let next = app.buttons["curlplan.map.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        for i in 1...4 {
            XCTAssertEqual(next.label, "Next stop, \(i) of 4")
            if i == 2 { capture("q011-timeline") }
            next.tap()
        }
        XCTAssertEqual(next.label, "Next stop, 1 of 4")
        app.buttons["Close stop"].tap()

        // A search with no match explains itself and can be undone.
        let search = app.textFields["curlplan.map.search"]
        search.tap(); search.typeText("zzzz\n")
        let empty = app.staticTexts["curlplan.map.empty"]
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertEqual(empty.label, "No clubs with people you met match “zzzz”")
        capture("q011-empty-search")
        app.buttons["curlplan.map.empty.reset"].tap()
        XCTAssertFalse(empty.waitForExistence(timeout: 1))
        XCTAssertTrue(chips.isSelected, "Show all goes back to All stops")
    }

    /// Audit #10 on a real season: the Wins and People filters explain an empty map.
    func testLocalSeasonMapEmptyFilters() {
        launchWithoutAccounts()
        startLocalSeason(search: "rocket", clubID: "rocket-city-curling-club")
        XCTAssertFalse(app.staticTexts["curlplan.demo.badge"].exists, "A real season is not marked as demo")
        tapAfterScrolling(app.buttons["curlplan.map.open.full"], name: "Open season map")
        XCTAssertTrue(app.buttons["curlplan.map.pin.rocket-city-curling-club"].waitForExistence(timeout: 10))
        let empty = app.staticTexts["curlplan.map.empty"]
        app.buttons["curlplan.map.filter.wins"].tap()
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertEqual(empty.label, "No wins recorded at your clubs yet")
        app.buttons["curlplan.map.filter.people"].tap()
        XCTAssertEqual(empty.label, "No one met at your clubs yet")
        capture("q011-local-empty")
        app.buttons["curlplan.map.filter.home"].tap()
        XCTAssertFalse(empty.exists)
        XCTAssertFalse(app.buttons["curlplan.map.timeline"].exists, "Home ice alone is not a timeline")
    }

    /// Setup prefills the last profile on a reused device, so clear a field before typing.
    private func replaceText(_ field: XCUIElement, with text: String) {
        field.tap()
        let current = field.value as? String ?? ""
        if !current.isEmpty, current != field.placeholderValue {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        field.typeText(text)
    }

    /// Picks a home club in setup, first clearing one carried over from the last profile.
    private func chooseHomeClub(search query: String, clubID: String) {
        let search = app.textFields["curlplan.onboarding.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let selected = app.buttons["curlplan.onboarding.selected"]
        if selected.exists { selected.tap() }
        replaceText(search, with: query + "\n")
        let club = app.buttons["curlplan.onboarding.club." + clubID]
        XCTAssertTrue(club.waitForExistence(timeout: 5), "Directory search finds \(clubID)")
        club.tap()
        XCTAssertTrue(selected.waitForExistence(timeout: 3), "The picked club shows as home ice")
    }

    private func launchWithoutAccounts() {
        XCUIDevice.shared.orientation = .portrait
        app.terminate()
        app.launchEnvironment["CURLPLAN_ACCOUNT_BACKEND_URL"] = "off"
        app.launchArguments = ["-curlplan-account-backend-off"]
        app.launch()
        if app.buttons["curlplan.onboarding.start"].waitForExistence(timeout: 3) { return }
        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 10))
        tab("Passport").tap()
        if app.buttons["curlplan.detail.back"].exists { app.buttons["curlplan.detail.back"].firstMatch.tap() }
        app.buttons["Open settings"].tap()
        confirmSignOut()
        XCTAssertTrue(app.buttons["curlplan.onboarding.start"].waitForExistence(timeout: 10))
    }

    private func enterDemo() {
        let enter = app.buttons["curlplan.demo.enter"]
        XCTAssertTrue(enter.waitForExistence(timeout: 5))
        enter.tap()
        XCTAssertTrue(tab("Passport").waitForExistence(timeout: 10))
    }

    private func startLocalSeason(search query: String, clubID: String) {
        app.buttons["curlplan.onboarding.start"].tap()
        let name = app.textFields["curlplan.onboarding.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        replaceText(name, with: "Pat Lee\n")
        tapAfterScrolling(app.buttons["Continue"], name: "Continue from position")
        chooseHomeClub(search: query, clubID: clubID)
        tapAfterScrolling(app.buttons["Make it home"], name: "Make it home")
        tapAfterScrolling(app.buttons["curlplan.onboarding.start.clean"], name: "This phone only")
        tapAfterScrolling(app.buttons["Continue"], name: "Continue from start mode")
        tapAfterScrolling(app.buttons["Looks good"], name: "Looks good")
        app.buttons["curlplan.onboarding.finish"].tap()
        XCTAssertTrue(app.buttons["curlplan.home." + clubID].waitForExistence(timeout: 10))
    }

    /// Audit #5: one review per user per club, no empty default save, edit CTA, prefilled form.
    func testOneReviewPerClubAndReviewFormPolish() throws {
        launchWithoutAccounts()
        enterDemo()
        tab("Passport").tap()
        app.buttons["curlplan.stop.kelowna"].tap()
        XCTAssertTrue(app.buttons["curlplan.club.tab.community"].waitForExistence(timeout: 5))
        app.buttons["curlplan.club.tab.community"].tap()

        let reviewCTA = app.buttons["curlplan.club.review"]
        XCTAssertTrue(reviewCTA.waitForExistence(timeout: 5))
        if reviewCTA.label == "Edit your review" {
            reviewCTA.tap()
            XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 3))
            app.buttons["Close"].tap()
            let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.review.actions.")).firstMatch
            for _ in 0..<5 {
                if actions.isHittable { break }
                app.swipeUp()
            }
            actions.tap(); app.buttons["Delete review"].tap()
            app.alerts.buttons["Delete review"].tap()
            XCTAssertTrue(reviewCTA.waitForExistence(timeout: 5))
        }
        XCTAssertEqual(reviewCTA.label, "Write a review")
        reviewCTA.tap()

        let save = app.buttons["Save"]
        let confirmDiscard = app.buttons["curlplan.review.discard.confirm"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        // Drafts survive relaunch, so an interrupted run can leave one behind.
        app.buttons["Discard draft"].tap()
        XCTAssertTrue(confirmDiscard.waitForExistence(timeout: 3))
        confirmDiscard.tap()

        reviewCTA.tap()
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertFalse(save.isEnabled, "An untouched default review cannot be saved")
        app.buttons["4 stars"].tap()
        XCTAssertTrue(save.isEnabled, "A star tap is enough to save")
        app.buttons["Close"].tap()

        reviewCTA.tap()
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertTrue(save.isEnabled, "Closing keeps the tapped-star draft")
        app.buttons["Discard draft"].tap()
        XCTAssertTrue(confirmDiscard.waitForExistence(timeout: 3))
        confirmDiscard.tap()

        reviewCTA.tap()
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertFalse(save.isEnabled, "A fresh form still needs a star tap or text")
        let field = app.textFields["Review"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        let note = "Club review " + UUID().uuidString.prefix(8)
        field.tap(); field.typeText(String(note)); hideAuditKeyboard()
        XCTAssertTrue(save.isEnabled, "Review text is enough to save")
        save.tap()

        XCTAssertTrue(reviewCTA.waitForExistence(timeout: 5))
        XCTAssertEqual(reviewCTA.label, "Edit your review")
        XCTAssertTrue(app.staticTexts[String(note)].waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.review.actions.")).count, 1)

        reviewCTA.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertEqual(field.value as? String, String(note), "Edit your review pre-populates the existing text")
        field.tap(); field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(" edited"); hideAuditKeyboard()
        app.buttons["2 stars"].tap()
        save.tap()
        XCTAssertTrue(app.staticTexts[String(note) + " edited"].waitForExistence(timeout: 3))
        XCTAssertEqual(reviewCTA.label, "Edit your review")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.review.actions.")).count, 1, "Saving again must not stack a second review")

        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = "Q006-one-review-per-club"; proof.lifetime = .keepAlways; add(proof)

        let actions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "curlplan.review.actions.")).firstMatch
        for _ in 0..<5 {
            if actions.isHittable { break }
            app.swipeUp()
        }
        actions.tap(); app.buttons["Delete review"].tap()
        app.alerts.buttons["Delete review"].tap()
        XCTAssertEqual(reviewCTA.label, "Write a review")
    }

    private func openTab(_ id: String, title: String) {
        let tabButton = tab(title == "Locker Room" ? "Locker" : title)
        XCTAssertTrue(tabButton.waitForExistence(timeout: 5), "\(title) tab must be reachable")
        tabButton.tap()
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), "\(title) screen must render")
        capture("tab-\(id)")
    }

    private func tab(_ title: String) -> XCUIElement {
        let phoneTab = app.tabBars.buttons[title]
        if phoneTab.exists { return phoneTab }
        // iPadOS 18 exposes its top tab strip as nested buttons, not a TabBar.
        return app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
    }

    private func tapAfterScrolling(_ element: XCUIElement, name: String) {
        scrollUntilHittable(element, name: name)
        element.tap()
    }

    private func scrollUntilHittable(_ element: XCUIElement, name: String) {
        for _ in 0..<6 {
            if element.isHittable { break }
            app.scrollViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "\(name) must remain reachable by scrolling")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func confirmSignOut() {
        let signOut = app.buttons["Sign out"]
        XCTAssertTrue(signOut.waitForExistence(timeout: 5))
        signOut.tap()
        let alert = app.alerts["Sign out?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Sign out asks for confirmation")
        XCTAssertTrue(alert.staticTexts["Your local season data remains on this device."].exists
                      || alert.staticTexts["Your season stays in your account. Unsynced changes remain on this device."].exists)
        // iOS lists an alert button with an identifier twice in the accessibility tree.
        alert.buttons["Sign out"].firstMatch.tap()
    }
}
