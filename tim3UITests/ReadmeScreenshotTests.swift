import XCTest

final class ReadmeScreenshotTests: Tim3TestCase {
    private static let checkout = "a1000000-0000-4000-8000-000000000001"
    private static let rateLimit = "a1000000-0000-4000-8000-000000000002"

    private var demo: URL!

    override func prepareEnvironment() throws {
        guard let folder = ProcessInfo.processInfo.environment["TIM3_DEMO_DIR"] else {
            throw XCTSkip("scripts/readme-screenshots.sh runs this test")
        }
        demo = URL(fileURLWithPath: folder, isDirectory: true)
    }

    override func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleAccentColor", "4", "-AppleHighlightColor", "0.698039 0.843137 1.000000 Blue"]
        app.launchEnvironment = [
            "CFFIXED_USER_HOME": demo.appendingPathComponent("home").path,
            "CLAUDE_CONFIG_DIR": demo.appendingPathComponent("claude-config").path,
            "TIM3_SUPPORT_DIR": demo.appendingPathComponent("support").path,
            "TIM3_TEST_SHELL": Self.repository.appendingPathComponent("TestSupport/bin/test-shell").path,
            "TIM3_TEST_LOG_DIR": demo.appendingPathComponent("logs").path,
            "XDG_CONFIG_HOME": demo.appendingPathComponent("xdg").path,
            "TIM3_TEST_MAIN_SCREEN": "1",
        ]
        return app
    }

    func testReadmeScreenshots() {
        app.launch()
        XCTAssertTrue(row(Self.checkout).waitForExistence(timeout: 10))
        resume(Self.rateLimit)
        row(Self.checkout).click()
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        request("reply")
        XCTAssertTrue(waitUntil { self.row(Self.rateLimit).value as? String == "New reply" })

        for appearance in ["Light", "Dark"] {
            let suffix = appearance.lowercased()
            chooseMenuItem(["View", "Appearance", appearance])
            row(Self.checkout).click()
            moveMouseAway()
            shot("sessions-\(suffix)")

            app.typeKey("0", modifierFlags: [.command, .option])
            moveMouseAway()
            shot("session-files-\(suffix)")
            app.typeKey("0", modifierFlags: [.command, .option])

            app.typeKey("p", modifierFlags: .command)
            let field = app.textFields["switcher-field"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.typeText("fix")
            moveMouseAway()
            shot("switcher-\(suffix)")
            field.typeKey(.escape, modifierFlags: [])
        }
    }

    private func moveMouseAway() {
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.98)).hover()
    }

    private var requests: URL {
        URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("tim3-readme", isDirectory: true)
    }

    private func request(_ name: String) {
        try? FileManager.default.createDirectory(at: requests, withIntermediateDirectories: true)
        try? Data().write(to: requests.appendingPathComponent("\(name).request"))
    }

    private func shot(_ name: String) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        let image = Self.repository.appendingPathComponent("build/readme/\(name).png")
        request(name)
        XCTAssertTrue(waitUntil { FileManager.default.fileExists(atPath: image.path) }, "no screenshot for \(name)")
    }
}
