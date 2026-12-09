import XCTest

final class NewReplyTests: Tim3TestCase {
    func testAReplyInAHiddenTerminalMarksItsRowUntilItIsShown() {
        launch()
        resume(Self.loginBug)
        app.typeText("reply-in 2\n")
        resume(Self.releaseNotes)

        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "New reply" })
        XCTAssertEqual(row(Self.releaseNotes).value as? String, "Running")
        checkpoint("16-new-reply")

        row(Self.loginBug).click()

        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "Running" })
    }

    func testAReplyMarksItsCollapsedFolder() {
        launch()
        resume(Self.loginBug)
        app.typeText("reply-in 2\n")
        resume(Self.releaseNotes)
        let alpha = app.descendants(matching: .any).matching(identifier: "project-alpha").firstMatch
        let folderDot = app.descendants(matching: .any).matching(identifier: "new-reply-alpha").firstMatch
        alpha.click()
        XCTAssertFalse(row(Self.loginBug).exists)

        XCTAssertTrue(folderDot.waitForExistence(timeout: 10))
        checkpoint("17-new-reply-collapsed")

        alpha.click()
        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "New reply" })
        XCTAssertFalse(folderDot.exists)
    }

    func testABellOrNotificationNoLongerMarksARow() {
        launch()
        resume(Self.loginBug)
        app.typeText("notify-in 1\n")
        app.typeText("bell-in 1\n")
        resume(Self.releaseNotes)

        RunLoop.current.run(until: Date().addingTimeInterval(3))

        XCTAssertEqual(row(Self.loginBug).value as? String, "Running")
    }

    func testWorkShowsInTheRowAndAStopWithoutAReplyMarksIt() {
        launch()
        resume(Self.loginBug)
        app.typeText("work 6\n")
        resume(Self.releaseNotes)

        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "Working" })
        XCTAssertEqual(row(Self.releaseNotes).value as? String, "Running")
        checkpoint("34-working")

        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "New reply" })
    }

    func testWorkThatStopsReportingEndsAfterFifteenSeconds() {
        launch()
        resume(Self.loginBug)
        app.typeText("work-stuck\n")
        resume(Self.releaseNotes)

        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "Working" })
        XCTAssertTrue(waitUntil(25) { self.row(Self.loginBug).value as? String == "New reply" })
    }

    func testTheVisibleTerminalShowsWorkButNeverGetsTheMark() {
        launch()
        resume(Self.loginBug)

        app.typeText("work 2\n")
        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "Working" })
        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "Running" })
        RunLoop.current.run(until: Date().addingTimeInterval(1))

        XCTAssertEqual(row(Self.loginBug).value as? String, "Running")
    }

    func testTheVisibleTerminalNeverGetsTheMark() {
        launch()
        resume(Self.loginBug)

        app.typeText("reply-in 0\n")
        XCTAssertTrue(waitUntil { self.screenText.contains("replied") })
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))

        XCTAssertEqual(row(Self.loginBug).value as? String, "Running")
    }

    func testMarkAsReadClearsTheMarkWithoutShowingTheTerminal() {
        launch()
        resume(Self.loginBug)
        app.typeText("reply-in 1\n")
        resume(Self.releaseNotes)
        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "New reply" })

        row(Self.loginBug).rightClick()
        app.menuItems["Mark as Read"].click()
        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "Running" })
        XCTAssertTrue(screenText.contains("stand-in claude session \(Self.releaseNotes)"))

        show(Self.loginBug)
        app.typeText("reply-in 1\n")
        show(Self.releaseNotes)
        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "New reply" })

        row(Self.loginBug).hover()
        let button = app.buttons["mark-as-read-\(Self.loginBug)"]
        XCTAssertTrue(button.waitForExistence(timeout: 3))
        button.click()
        XCTAssertTrue(waitUntil { self.row(Self.loginBug).value as? String == "Running" })
    }

}
