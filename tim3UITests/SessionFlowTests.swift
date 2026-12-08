import XCTest

final class SessionFlowTests: Tim3TestCase {
    func testSidebarGroupsByFolderNewestFirstAndHidesUnopenableSessions() {
        launch()

        let alpha = app.descendants(matching: .any)["project-alpha"]
        let beta = app.descendants(matching: .any)["project-beta"]
        let gamma = app.descendants(matching: .any)["project-gamma"]
        XCTAssertTrue(alpha.exists && beta.exists && gamma.exists)
        XCTAssertLessThan(alpha.frame.minY, beta.frame.minY)
        XCTAssertLessThan(beta.frame.minY, gamma.frame.minY)

        let alphaRows = [Self.loginBug, Self.refactorAuth, Self.darkMode].map(row)
        XCTAssertEqual(alphaRows.map { $0.label }, ["Fix login redirect loop", "Refactor auth", "Add a dark mode toggle to the settings page"])
        XCTAssertLessThan(alphaRows[0].frame.minY, alphaRows[1].frame.minY)
        XCTAssertLessThan(alphaRows[1].frame.minY, alphaRows[2].frame.minY)
        XCTAssertLessThan(alphaRows[2].frame.minY, beta.frame.minY)
        XCTAssertEqual(row(Self.releaseNotes).label, "Write release notes for 2.4")
        XCTAssertEqual(row(Self.legacySummary).label, "Migrate CI to GitHub Actions")

        for hidden in [Self.headless, Self.emptySession, Self.deletedFolder] {
            XCTAssertFalse(row(hidden).exists, "session \(hidden) should be hidden")
        }
        checkpoint("01-sidebar")
    }

    func testAClickShowsARecapAndResumeRunsResumeInTheSessionFolder() {
        launch()

        row(Self.loginBug).click()
        let resumeButton = app.buttons["resume-button"]
        XCTAssertTrue(resumeButton.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["last-prompt-text"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["last-prompt-text"].value as? String, "The login page loops back to itself after OAuth. Find out why.")
        XCTAssertEqual(app.staticTexts["last-reply-text"].value as? String, "The OAuth callback redirects to /login before the session cookie is set.")
        XCTAssertFalse(app.staticTexts["recap-text"].exists)
        XCTAssertTrue(claudeLog.isEmpty)
        checkpoint("27-recap")

        resumeButton.click()

        XCTAssertTrue(waitUntil { self.claudeLog.count == 1 })
        XCTAssertTrue(claudeLog[0].hasSuffix("cwd=\(folder("alpha")) args=--resume \(Self.loginBug)"), claudeLog[0])
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(Self.loginBug)") }, screenText)
        XCTAssertEqual(row(Self.loginBug).value as? String, "Running")
        checkpoint("02-resumed-session")
    }

    func testNewSessionFromAProjectHeaderRunsClaudeAndBindsToTheNewSession() {
        launch()

        app.descendants(matching: .any)["project-beta"].hover()
        app.buttons["new-session-in-beta"].click()

        XCTAssertTrue(waitUntil { self.claudeLog.count == 1 })
        XCTAssertTrue(claudeLog[0].hasSuffix("cwd=\(folder("beta")) args="), claudeLog[0])
        XCTAssertTrue(newSessionRow.waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session") })
        checkpoint("03-new-session")

        app.typeText("ship the beta build\n")

        let bound = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'ship the beta build'")).firstMatch
        XCTAssertTrue(bound.waitForExistence(timeout: 10))
        XCTAssertTrue(bound.identifier.hasPrefix("session-"))
        XCTAssertFalse(newSessionRow.exists)
        XCTAssertEqual(bound.value as? String, "Running")
        XCTAssertTrue(screenText.contains("got: ship the beta build"))
        checkpoint("04-new-session-bound")
    }

    func testSwitchingSessionsKeepsTheOtherTerminalsRunning() {
        launch()

        resume(Self.loginBug)
        resume(Self.releaseNotes)
        XCTAssertFalse(screenText.contains("session \(Self.loginBug)"))

        RunLoop.current.run(until: Date().addingTimeInterval(3))
        XCTAssertLessThan(heartbeatAge(Self.loginBug) ?? 99, 2.5)
        XCTAssertEqual(row(Self.loginBug).value as? String, "Running")

        row(Self.loginBug).click()
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.loginBug)") })
        XCTAssertEqual(claudeLog.count, 2)
        checkpoint("05-switched-back")
    }

    func testDontAskAgainStopsSessionsWithoutTheQuestion() {
        launch()
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.loginBug)") })

        app.typeKey("w", modifierFlags: .command)
        let dontAsk = app.checkBoxes["Don't ask again"]
        XCTAssertTrue(dontAsk.waitForExistence(timeout: 5))
        dontAsk.click()
        app.buttons["Stop Session"].click()
        XCTAssertTrue(waitUntil { (self.row(Self.loginBug).value as? String) == "Not running" })
        XCTAssertTrue(waitUntil { self.settingsJSON["asksBeforeStopping"] as? Bool == false })

        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { (self.row(Self.loginBug).value as? String) != "Not running" })
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(waitUntil { (self.row(Self.loginBug).value as? String) == "Not running" })
        XCTAssertFalse(app.staticTexts["Stop this session?"].exists)
    }

    func testStopSessionEndsItAndShowsTheResumePlaceholder() {
        launch()

        resume(Self.refactorAuth)
        XCTAssertTrue(waitUntil { (try? String(contentsOfFile: self.sessionFile(Self.refactorAuth) ?? "", encoding: .utf8))?.contains("permission-mode") == true })
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        XCTAssertLessThan(row(Self.loginBug).frame.minY, row(Self.refactorAuth).frame.minY)

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["Stop this session?"].waitForExistence(timeout: 5))
        let stop = app.buttons["Stop Session"]
        XCTAssertTrue(stop.exists)
        stop.click()

        XCTAssertTrue(app.buttons["resume-button"].waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { (self.row(Self.refactorAuth).value as? String) == "Not running" })
        XCTAssertTrue(waitUntil { !FileManager.default.fileExists(atPath: self.path("claude-config/sessions")) || ((try? FileManager.default.contentsOfDirectory(atPath: self.path("claude-config/sessions"))) ?? []).isEmpty })
        XCTAssertTrue(waitUntil { (try? String(contentsOfFile: self.sessionFile(Self.refactorAuth) ?? "", encoding: .utf8))?.contains("cost-state") == true })
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        XCTAssertLessThan(row(Self.loginBug).frame.minY, row(Self.refactorAuth).frame.minY)
        XCTAssertLessThan(row(Self.refactorAuth).frame.minY, row(Self.darkMode).frame.minY)
        checkpoint("06-closed-terminal")

        row(Self.refactorAuth).rightClick()
        let resumeItem = app.menuItems["Resume"]
        XCTAssertTrue(resumeItem.waitForExistence(timeout: 3))
        XCTAssertFalse(app.menuItems["Stop Session"].exists)
        resumeItem.click()
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.refactorAuth)") })
        XCTAssertEqual(claudeLog.count, 2)

        app.buttons["resume-button"].click()
        XCTAssertTrue(waitUntil { self.claudeLog.count == 2 })
    }

    func testArrowKeysOnlySelectAndReturnOpens() {
        launch()

        app.descendants(matching: .any)["sidebar"].click()
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])

        XCTAssertTrue(app.buttons["resume-button"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Refactor auth"].exists)
        XCTAssertTrue(claudeLog.isEmpty)

        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(waitUntil { self.claudeLog.count == 1 })
        XCTAssertTrue(claudeLog[0].hasSuffix("args=--resume \(Self.refactorAuth)"))
    }
}
