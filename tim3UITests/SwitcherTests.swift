import XCTest

final class SwitcherTests: Tim3TestCase {
    private var field: XCUIElement {
        app.textFields["switcher-field"]
    }

    private var results: XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "switcher-row")
    }

    private func openSwitcher() {
        app.typeKey("p", modifierFlags: .command)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(waitForKeyboardFocus(field))
    }

    func testCommandPFindsASessionByTitleAndShowsIt() {
        launch()
        openSwitcher()
        XCTAssertEqual(results.count, 5)

        field.typeText("release")
        XCTAssertTrue(waitUntil { self.results.count == 1 })
        XCTAssertEqual(results.firstMatch.label, "Write release notes for 2.4")
        checkpoint("18-switcher")
        field.typeText("\n")

        XCTAssertTrue(waitUntil { !self.field.exists })
        XCTAssertTrue(waitUntil { self.row(Self.releaseNotes).isSelected })
        XCTAssertTrue(app.buttons["resume-button"].waitForExistence(timeout: 5))
        XCTAssertTrue(claudeLog.isEmpty)
    }

    func testFolderNamesMatchAndArrowKeysPickAResult() {
        launch()
        openSwitcher()

        field.typeText("alpha")
        XCTAssertTrue(waitUntil { self.results.count == 3 })
        XCTAssertEqual(results.allElementsBoundByIndex.map { $0.label }, [
            "Fix login redirect loop",
            "Refactor auth",
            "Add a dark mode toggle to the settings page",
        ])
        field.typeKey(.downArrow, modifierFlags: [])
        field.typeKey(.downArrow, modifierFlags: [])
        field.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(results.element(boundBy: 1).isSelected)
        field.typeKey(.return, modifierFlags: [])

        XCTAssertTrue(waitUntil { self.row(Self.refactorAuth).isSelected })
        XCTAssertTrue(claudeLog.isEmpty)
    }

    func testAClickOutsideClosesAndAClickOnAResultShowsIt() {
        launch()
        openSwitcher()
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.9)).click()
        XCTAssertTrue(waitUntil { !self.field.exists })

        openSwitcher()
        field.typeText("dark mode")
        XCTAssertTrue(waitUntil { self.results.count == 1 })
        results.firstMatch.click()

        XCTAssertTrue(waitUntil { self.row(Self.darkMode).isSelected })
        XCTAssertFalse(field.exists)
        XCTAssertTrue(claudeLog.isEmpty)
    }

    func testEscapeClosesWithoutOpeningAnything() {
        launch()
        openSwitcher()
        field.typeText("login")

        field.typeKey(.escape, modifierFlags: [])

        XCTAssertTrue(waitUntil { !self.field.exists })
        XCTAssertTrue(claudeLog.isEmpty)
    }

    func testCommandNumberJumpsBetweenRunningTerminalsInOpenOrder() {
        launch()
        resume(Self.releaseNotes)
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(Self.releaseNotes)") })
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(Self.loginBug)") })

        app.typeKey("1", modifierFlags: .command)
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(Self.releaseNotes)") })
        XCTAssertTrue(row(Self.releaseNotes).isSelected)

        app.typeKey("2", modifierFlags: .command)
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(Self.loginBug)") })
        XCTAssertTrue(row(Self.loginBug).isSelected)

        app.menuBars.firstMatch.menuBarItems["Go"].click()
        XCTAssertTrue(app.menuItems["Write release notes for 2.4"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.menuItems["Fix login redirect loop"].exists)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertEqual(claudeLog.count, 2)
    }
}
