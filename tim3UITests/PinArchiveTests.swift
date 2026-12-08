import XCTest

final class PinArchiveTests: Tim3TestCase {
    private var pinnedHeader: XCUIElement {
        app.descendants(matching: .any)["pinned-header"]
    }

    private var pinDropZone: XCUIElement {
        app.descendants(matching: .any)["pin-drop-zone"]
    }

    private func project(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["project-\(name)"]
    }

    private func archivedRow(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["archived-\(name)"]
    }

    private func savedSet(_ key: String) -> [String]? {
        settingsJSON[key] as? [String]
    }

    func testPinMovesASessionToThePinnedSectionAcrossRelaunch() {
        launch()
        XCTAssertTrue(pinnedHeader.waitForExistence(timeout: 5))
        XCTAssertTrue(pinDropZone.exists)
        XCTAssertLessThan(pinDropZone.frame.maxY, project("alpha").frame.minY)

        row(Self.legacySummary).rightClick()
        app.menuItems["Pin"].click()

        XCTAssertTrue(waitUntil { !self.pinDropZone.exists })
        XCTAssertTrue(waitUntil { !self.project("gamma").exists })
        XCTAssertLessThan(pinnedHeader.frame.minY, row(Self.legacySummary).frame.minY)
        XCTAssertLessThan(row(Self.legacySummary).frame.minY, project("alpha").frame.minY)
        XCTAssertTrue(waitUntil { self.savedSet("pinnedSessions") == [Self.legacySummary] })
        checkpoint("20-pinned")

        pinnedHeader.click()
        XCTAssertTrue(waitUntil { !self.row(Self.legacySummary).exists })
        pinnedHeader.click()
        XCTAssertTrue(row(Self.legacySummary).waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { self.settingsJSON["pinnedCollapsed"] as? Bool == false })

        app.terminate()
        app = makeApp()
        launch()
        XCTAssertTrue(pinnedHeader.waitForExistence(timeout: 5))
        XCTAssertLessThan(row(Self.legacySummary).frame.minY, project("alpha").frame.minY)

        row(Self.legacySummary).rightClick()
        app.menuItems["Unpin"].click()
        XCTAssertTrue(pinDropZone.waitForExistence(timeout: 5))
        XCTAssertTrue(pinnedHeader.exists)
        XCTAssertTrue(project("gamma").waitForExistence(timeout: 5))
        XCTAssertLessThan(project("gamma").frame.minY, row(Self.legacySummary).frame.minY)
    }

    func testAPinnedRowOffersUnpinInTheSameRun() {
        launch()
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { (self.row(Self.loginBug).value as? String) == "Running" })

        for sessionID in [Self.loginBug, Self.legacySummary] {
            row(sessionID).rightClick()
            app.menuItems["Pin"].click()
            XCTAssertTrue(waitUntil { self.savedSet("pinnedSessions")?.contains(sessionID) == true })
            XCTAssertTrue(waitUntil { self.row(sessionID).frame.maxY < self.project("alpha").frame.minY })

            row(sessionID).rightClick()
            XCTAssertTrue(app.menuItems["Unpin"].waitForExistence(timeout: 3), "pinned row \(sessionID) offers no Unpin")
            XCTAssertFalse(app.menuItems["Pin"].exists)
            app.menuItems["Unpin"].click()
            XCTAssertTrue(waitUntil { self.savedSet("pinnedSessions")?.contains(sessionID) == false })

            row(sessionID).rightClick()
            XCTAssertTrue(app.menuItems["Pin"].waitForExistence(timeout: 3), "unpinned row \(sessionID) offers no Pin")
            app.typeKey(.escape, modifierFlags: [])
        }
    }

    func testHoverButtonsPinUnpinAndArchive() {
        launch()

        row(Self.legacySummary).hover()
        let pin = app.buttons["pin-\(Self.legacySummary)"]
        XCTAssertTrue(pin.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["archive-\(Self.legacySummary)"].exists)
        XCTAssertFalse(app.buttons["stop-session-\(Self.legacySummary)"].exists)
        checkpoint("25-row-actions")
        pin.click()
        XCTAssertTrue(waitUntil { self.savedSet("pinnedSessions") == [Self.legacySummary] })
        XCTAssertTrue(waitUntil { self.row(Self.legacySummary).frame.maxY < self.project("alpha").frame.minY })

        row(Self.legacySummary).hover()
        let unpin = app.buttons["unpin-\(Self.legacySummary)"]
        XCTAssertTrue(unpin.waitForExistence(timeout: 3))
        unpin.click()
        XCTAssertTrue(waitUntil { self.savedSet("pinnedSessions") == [] })
        XCTAssertTrue(waitUntil { self.row(Self.legacySummary).frame.minY > self.project("gamma").frame.minY })

        row(Self.darkMode).hover()
        let archive = app.buttons["archive-\(Self.darkMode)"]
        XCTAssertTrue(archive.waitForExistence(timeout: 3))
        archive.click()
        XCTAssertTrue(waitUntil { !self.row(Self.darkMode).exists })
        XCTAssertTrue(waitUntil { self.savedSet("archivedSessions") == [Self.darkMode] })
    }

    func testTheSelectedRowShowsItsButtonsWhileTheSidebarHasFocus() {
        launch()
        app.descendants(matching: .any)["sidebar"].click()
        app.typeKey(.downArrow, modifierFlags: [])

        XCTAssertTrue(app.buttons["pin-\(Self.loginBug)"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["pin-\(Self.refactorAuth)"].exists)

        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(app.buttons["pin-\(Self.refactorAuth)"].waitForExistence(timeout: 3))
        XCTAssertTrue(waitUntil { !self.app.buttons["pin-\(Self.loginBug)"].exists })
    }

    func testDragIntoAndOutOfPinned() {
        launch()
        XCTAssertTrue(pinDropZone.waitForExistence(timeout: 5))
        let alphaTop = project("alpha").frame.minY

        drag(row(Self.legacySummary), to: pinDropZone.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertTrue(waitUntil { self.savedSet("pinnedSessions") == [Self.legacySummary] })
        XCTAssertTrue(waitUntil { !self.pinDropZone.exists })
        XCTAssertEqual(project("alpha").frame.minY, alphaTop)

        drag(row(Self.darkMode), to: pinnedHeader.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertTrue(waitUntil { Set(self.savedSet("pinnedSessions") ?? []) == [Self.legacySummary, Self.darkMode] })
        checkpoint("26-dragged-to-pinned")

        drag(row(Self.legacySummary), to: project("alpha").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertTrue(waitUntil { self.savedSet("pinnedSessions") == [Self.darkMode] })
        XCTAssertTrue(project("gamma").waitForExistence(timeout: 5))
    }

    private func drag(_ element: XCUIElement, to target: XCUICoordinate) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
            .click(forDuration: 0.3, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.5)
    }

    func testArchiveMovesASessionIntoItsFoldersArchivedRow() {
        launch()
        XCTAssertFalse(archivedRow("alpha").exists)

        row(Self.darkMode).rightClick()
        app.menuItems["Archive"].click()
        XCTAssertTrue(waitUntil { !self.row(Self.darkMode).exists })
        XCTAssertTrue(waitUntil { self.savedSet("archivedSessions") == [Self.darkMode] })
        XCTAssertTrue(archivedRow("alpha").waitForExistence(timeout: 5))
        XCTAssertEqual(archivedRow("alpha").label, "Archived (1)")
        XCTAssertGreaterThan(archivedRow("alpha").frame.minY, row(Self.refactorAuth).frame.minY)

        archivedRow("alpha").click()
        XCTAssertTrue(row(Self.darkMode).waitForExistence(timeout: 5))
        XCTAssertEqual(row(Self.darkMode).value as? String, "Archived")
        XCTAssertGreaterThan(row(Self.darkMode).frame.minY, archivedRow("alpha").frame.minY)
        XCTAssertTrue(waitUntil { self.savedSet("expandedArchives") == [self.folder("alpha")] })
        checkpoint("21-archived-row")

        archivedRow("alpha").click()
        XCTAssertTrue(waitUntil { !self.row(Self.darkMode).exists })
        archivedRow("alpha").click()
        XCTAssertTrue(row(Self.darkMode).waitForExistence(timeout: 5))

        row(Self.darkMode).rightClick()
        app.menuItems["Unarchive"].click()
        XCTAssertTrue(waitUntil { (self.row(Self.darkMode).value as? String) == "Not running" })
        XCTAssertTrue(waitUntil { self.savedSet("archivedSessions") == [] })
        XCTAssertTrue(waitUntil { !self.archivedRow("alpha").exists })

        row(Self.legacySummary).rightClick()
        app.menuItems["Archive"].click()
        XCTAssertTrue(archivedRow("gamma").waitForExistence(timeout: 5))
        XCTAssertTrue(project("gamma").exists)
        XCTAssertFalse(row(Self.legacySummary).exists)
    }

    func testShiftClickSelectsARangeAndTheMenuActsOnAll() {
        launch()
        row(Self.loginBug).click()
        XCTAssertTrue(app.buttons["resume-button"].waitForExistence(timeout: 5))
        click(Self.darkMode, with: .shift)
        XCTAssertTrue(waitUntil { self.row(Self.refactorAuth).isSelected && self.row(Self.darkMode).isSelected })
        XCTAssertTrue(row(Self.loginBug).isSelected)
        XCTAssertFalse(row(Self.legacySummary).isSelected)
        checkpoint("29-many-selected")

        row(Self.refactorAuth).rightClick()
        XCTAssertTrue(app.menuItems["Archive 3 Sessions"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.menuItems["Pin 3 Sessions"].exists)
        XCTAssertFalse(app.menuItems["Rename…"].exists)
        app.menuItems["Archive 3 Sessions"].click()
        XCTAssertTrue(waitUntil {
            Set(self.savedSet("archivedSessions") ?? []) == [Self.loginBug, Self.refactorAuth, Self.darkMode]
        })
        XCTAssertTrue(waitUntil { !self.row(Self.loginBug).exists && !self.row(Self.darkMode).exists })
        XCTAssertEqual(archivedRow("alpha").label, "Archived (3)")
        XCTAssertFalse(app.buttons["resume-button"].exists)
        XCTAssertTrue(claudeLog.isEmpty)
    }

    func testCommandClickTogglesAndTheButtonsActOnTheSelection() {
        launch()
        row(Self.refactorAuth).click()
        XCTAssertTrue(app.staticTexts["Refactor auth"].waitForExistence(timeout: 5))
        click(Self.legacySummary, with: .command)
        click(Self.releaseNotes, with: .command)
        XCTAssertTrue(waitUntil { self.row(Self.legacySummary).isSelected && self.row(Self.releaseNotes).isSelected })
        click(Self.releaseNotes, with: .command)
        XCTAssertTrue(waitUntil { !self.row(Self.releaseNotes).isSelected })
        XCTAssertTrue(row(Self.refactorAuth).isSelected)
        XCTAssertTrue(app.staticTexts["Refactor auth"].exists)
        XCTAssertFalse(app.staticTexts["Migrate CI to GitHub Actions"].exists)
        XCTAssertFalse(app.staticTexts["Write release notes for 2.4"].exists)

        row(Self.legacySummary).hover()
        let pin = app.buttons["pin-\(Self.legacySummary)"]
        XCTAssertTrue(pin.waitForExistence(timeout: 3))
        XCTAssertEqual(pin.label, "Pin 2 Sessions")
        pin.click()
        XCTAssertTrue(waitUntil { Set(self.savedSet("pinnedSessions") ?? []) == [Self.refactorAuth, Self.legacySummary] })
        XCTAssertTrue(waitUntil { !self.row(Self.legacySummary).isSelected })
        XCTAssertTrue(row(Self.refactorAuth).isSelected)

        row(Self.releaseNotes).hover()
        XCTAssertEqual(app.buttons["pin-\(Self.releaseNotes)"].label, "Pin")
    }

    func testDraggingASelectionPinsAllOfIt() {
        launch()
        XCTAssertTrue(pinDropZone.waitForExistence(timeout: 5))
        row(Self.loginBug).click()
        click(Self.darkMode, with: .shift)
        XCTAssertTrue(waitUntil { self.row(Self.darkMode).isSelected })

        drag(row(Self.refactorAuth), to: pinDropZone.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertTrue(waitUntil {
            Set(self.savedSet("pinnedSessions") ?? []) == [Self.loginBug, Self.refactorAuth, Self.darkMode]
        })
        XCTAssertTrue(waitUntil { !self.project("alpha").exists })
        checkpoint("30-dragged-selection")
    }

    func testStoppingManySessionsAsksOnce() {
        launch()
        resume(Self.loginBug)
        resume(Self.refactorAuth)
        show(Self.loginBug)
        click(Self.refactorAuth, with: .command)
        XCTAssertTrue(waitUntil { self.row(Self.refactorAuth).isSelected && self.row(Self.loginBug).isSelected })

        row(Self.loginBug).rightClick()
        let stopAll = app.menuItems["Stop 2 Sessions"]
        XCTAssertTrue(stopAll.waitForExistence(timeout: 3))
        XCTAssertFalse(app.menuItems["Archive 2 Sessions"].exists)
        stopAll.click()
        XCTAssertTrue(app.staticTexts["Stop 2 sessions?"].waitForExistence(timeout: 5))
        app.buttons["Stop Sessions"].click()
        XCTAssertTrue(waitUntil {
            (self.row(Self.loginBug).value as? String) == "Not running"
                && (self.row(Self.refactorAuth).value as? String) == "Not running"
        })
    }

    func testStopAndArchiveStopsTheSessionAndArchivesIt() {
        launch()
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.loginBug)") })

        row(Self.loginBug).rightClick()
        let stopAndArchive = app.menuItems["Stop and Archive"]
        XCTAssertTrue(stopAndArchive.waitForExistence(timeout: 3))
        stopAndArchive.click()
        XCTAssertTrue(app.staticTexts["Stop and archive this session?"].waitForExistence(timeout: 5))
        checkpoint("32-stop-and-archive")
        app.buttons["Stop and Archive"].click()

        XCTAssertTrue(waitUntil { self.savedSet("archivedSessions")?.contains(Self.loginBug) == true })
        XCTAssertTrue(waitUntil { !self.row(Self.loginBug).exists })
        XCTAssertTrue(waitUntil { (self.settingsJSON["openTerminals"] as? [Any])?.count == 0 })
    }

    private func click(_ sessionID: String, with modifiers: XCUIElement.KeyModifierFlags) {
        XCUIElement.perform(withKeyModifiers: modifiers) {
            row(sessionID).click()
        }
    }

    func testArchiveAllSkipsRunningSessionsAndTheSwitcherFindsAndUnarchives() {
        launch()
        resume(Self.loginBug)

        row(Self.loginBug).rightClick()
        XCTAssertTrue(app.menuItems["Pin"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.menuItems["Archive"].exists)
        app.typeKey(.escape, modifierFlags: [])

        project("alpha").rightClick()
        app.menuItems["Archive All Sessions"].click()
        XCTAssertTrue(waitUntil { !self.row(Self.refactorAuth).exists && !self.row(Self.darkMode).exists })
        XCTAssertEqual(row(Self.loginBug).value as? String, "Running")
        XCTAssertEqual(Set(savedSet("archivedSessions") ?? []), [Self.refactorAuth, Self.darkMode])

        app.typeKey("p", modifierFlags: .command)
        let field = app.textFields["switcher-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(waitForKeyboardFocus(field))
        field.typeText("dark mode")
        let result = app.descendants(matching: .any).matching(identifier: "switcher-row").firstMatch
        XCTAssertTrue(waitUntil { result.label == "Add a dark mode toggle to the settings page" })
        XCTAssertEqual(result.value as? String, "Archived")
        checkpoint("22-switcher-archived")
        field.typeText("\n")

        XCTAssertTrue(app.buttons["resume-button"].waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { (self.row(Self.darkMode).value as? String) == "Not running" })
        XCTAssertTrue(row(Self.darkMode).isSelected)
        XCTAssertEqual(claudeLog.count, 1)
        XCTAssertFalse(row(Self.refactorAuth).exists)
        XCTAssertTrue(waitUntil { self.savedSet("archivedSessions") == [Self.refactorAuth] })
    }
}
