import XCTest

final class AppearanceTests: Tim3TestCase {
    func testAppearanceSwitchFollowsInTheTerminal() {
        launch()
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.loginBug)") })

        chooseMenuItem(["View", "Appearance", "Light"])
        XCTAssertTrue(waitUntil { self.settingsJSON["appearance"] as? String == "light" })
        XCTAssertTrue(waitUntil { self.canvasBackground == "#FAFBFC" }, canvasBackground)
        checkpoint("08-light")

        app.buttons["appearance-button"].click()
        XCTAssertTrue(waitUntil { self.settingsJSON["appearance"] as? String == "dark" })
        XCTAssertTrue(waitUntil { self.canvasBackground == "#1E2229" }, canvasBackground)
        checkpoint("09-dark")

        chooseMenuItem(["View", "Appearance", "System"])
        XCTAssertTrue(waitUntil { self.settingsJSON["appearance"] as? String == "system" })
    }

    func testTerminalThemeMenuAppliesCuratedThemesAndTheUserConfig() {
        launch()
        chooseMenuItem(["View", "Appearance", "Light"])
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.loginBug)") })

        chooseMenuItem(["View", "Terminal Theme", "Catppuccin Mocha"])
        XCTAssertTrue(waitUntil { self.settingsJSON["terminalTheme"] as? String == "catppuccinMocha" })
        XCTAssertTrue(waitUntil { self.canvasBackground == "#1E1E2E" }, canvasBackground)
        checkpoint("10-theme-catppuccin-mocha")

        chooseMenuItem(["View", "Terminal Theme", "Rosé Pine Dawn"])
        XCTAssertTrue(waitUntil { self.canvasBackground == "#FAF4ED" }, canvasBackground)

        chooseMenuItem(["View", "Terminal Theme", "Use my Ghostty config"])
        XCTAssertTrue(waitUntil { self.settingsJSON["terminalTheme"] as? String == "ghostty" })
        XCTAssertTrue(waitUntil { self.canvasBackground == "#282C34" }, canvasBackground)
        checkpoint("11-theme-ghostty-defaults")

        chooseMenuItem(["View", "Terminal Theme", "tim3"])
        XCTAssertTrue(waitUntil { self.canvasBackground == "#FAFBFC" }, canvasBackground)
    }

    func testThemeChoiceSurvivesARelaunch() {
        launch()
        chooseMenuItem(["View", "Terminal Theme", "Tokyo Night"])
        XCTAssertTrue(waitUntil { self.settingsJSON["terminalTheme"] as? String == "tokyoNight" })

        app.terminate()
        app = makeApp()
        launch()
        XCTAssertTrue(waitUntil { self.canvasBackground == "#1A1B26" }, canvasBackground)
    }
}

final class GhosttyConfigTests: Tim3TestCase {
    override func prepareEnvironment() throws {
        let folder = environment.appendingPathComponent("xdg/ghostty", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("background = #203040\nforeground = #E0E0E0\n".utf8).write(to: folder.appendingPathComponent("config"))
    }

    func testUserGhosttyColorsWinOverTheTim3Theme() {
        launch()
        XCTAssertTrue(waitUntil { self.canvasBackground == "#203040" }, canvasBackground)
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("session \(Self.loginBug)") })
        checkpoint("12-user-ghostty-colors")

        chooseMenuItem(["View", "Terminal Theme", "Catppuccin Latte"])
        XCTAssertTrue(waitUntil { self.canvasBackground == "#EFF1F5" }, canvasBackground)
    }
}
