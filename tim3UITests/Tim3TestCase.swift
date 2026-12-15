import XCTest

@MainActor
class Tim3TestCase: XCTestCase {
    static let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    static let loginBug = "11111111-1111-4111-8111-111111111111"
    static let refactorAuth = "22222222-2222-4222-8222-222222222222"
    static let darkMode = "33333333-3333-4333-8333-333333333333"
    static let emptySession = "77777777-7777-4777-8777-777777777777"
    static let releaseNotes = "44444444-4444-4444-8444-444444444444"
    static let headless = "55555555-5555-4555-8555-555555555555"
    static let legacySummary = "66666666-6666-4666-8666-666666666666"
    static let deletedFolder = "88888888-8888-4888-8888-888888888888"

    var environment: URL!
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        let requested = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("tim3-ui-\(UUID().uuidString)")
        let script = Self.repository.appendingPathComponent("scripts/make-test-env.sh")
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-f", script.path, requested.path]
        process.standardOutput = output
        try process.run()
        process.waitUntilExit()
        let printed = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard process.terminationStatus == 0, !printed.isEmpty else {
            XCTFail("could not build the test environment; tim3 is not launched without it")
            throw CancellationError()
        }
        environment = URL(fileURLWithPath: printed, isDirectory: true)
        try prepareEnvironment()
        app = makeApp()
    }

    override func tearDown() async throws {
        app?.terminate()
        guard let environment else { return }
        let kill = Process()
        kill.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        kill.arguments = ["-f", environment.path]
        try? kill.run()
        kill.waitUntilExit()
        try? FileManager.default.removeItem(at: environment)
    }

    func prepareEnvironment() throws {}

    func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = [
            "CLAUDE_CONFIG_DIR": path("claude-config"),
            "TIM3_SUPPORT_DIR": path("support"),
            "TIM3_TEST_SHELL": Self.repository.appendingPathComponent("TestSupport/bin/test-shell").path,
            "TIM3_TEST_LOG_DIR": path("logs"),
            "XDG_CONFIG_HOME": path("xdg"),
            "TIM3_TEST_MAIN_SCREEN": "1",
        ]
        return app
    }

    func launch() {
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(row(Self.loginBug).waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
    }

    func path(_ relative: String) -> String {
        environment.appendingPathComponent(relative).path
    }

    func folder(_ name: String) -> String {
        path("projects/\(name)")
    }

    func row(_ sessionID: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "session-\(sessionID)").firstMatch
    }

    func resume(_ sessionID: String) {
        row(sessionID).click()
        let button = app.buttons["resume-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.click()
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(sessionID)") })
    }

    func show(_ sessionID: String) {
        row(sessionID).click()
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(sessionID)") })
    }

    func sessionFile(_ sessionID: String) -> String? {
        let projects = path("claude-config/projects")
        let folders = (try? FileManager.default.contentsOfDirectory(atPath: projects)) ?? []
        return folders.map { "\(projects)/\($0)/\(sessionID).jsonl" }.first { FileManager.default.fileExists(atPath: $0) }
    }

    var newSessionRow: XCUIElement {
        app.descendants(matching: .any).matching(identifier: "new-session-row").firstMatch
    }

    var terminal: XCUIElement {
        app.textViews.matching(identifier: "terminal").firstMatch
    }

    var screenText: String {
        (try? terminal.snapshot().value as? String) ?? ""
    }

    var claudeLog: [String] {
        let text = (try? String(contentsOfFile: path("logs/claude.log"), encoding: .utf8)) ?? ""
        return text.split(separator: "\n").map(String.init)
    }

    var settingsJSON: [String: Any] {
        guard let data = FileManager.default.contents(atPath: path("support/tim3.json")),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return object
    }

    @discardableResult
    func waitUntil(_ timeout: TimeInterval = 10, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }

    func heartbeatAge(_ sessionID: String) -> TimeInterval? {
        let file = path("logs/heartbeat-\(sessionID)")
        guard let date = (try? FileManager.default.attributesOfItem(atPath: file))?[.modificationDate] as? Date else {
            return nil
        }
        return Date().timeIntervalSince(date)
    }

    func checkpoint(_ name: String) {
        guard ProcessInfo.processInfo.environment["TIM3_UAT"] == "1" else { return }
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        let requests = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("tim3-uat", isDirectory: true)
        let image = Self.repository.appendingPathComponent("build/uat/\(name).png")
        let frame = app.windows.firstMatch.frame
        let rect = "\(Int(frame.minX)),\(Int(frame.minY)),\(Int(frame.width)),\(Int(frame.height))"
        let started = Date()
        try? FileManager.default.createDirectory(at: requests, withIntermediateDirectories: true)
        try? rect.write(to: requests.appendingPathComponent("\(name).request"), atomically: true, encoding: .utf8)
        waitUntil(10) {
            let modified = (try? FileManager.default.attributesOfItem(atPath: image.path))?[.modificationDate] as? Date
            return (modified ?? .distantPast) >= started
        }
    }

    func waitForKeyboardFocus(_ element: XCUIElement) -> Bool {
        waitUntil(5) { (element.value(forKey: "hasKeyboardFocus") as? Bool) == true }
    }

    var canvasBackground: String {
        app.descendants(matching: .any).matching(identifier: "canvas").firstMatch.value as? String ?? ""
    }

    func chooseMenuItem(_ path: [String]) {
        let menu = app.menuBars.firstMatch.menuBarItems[path[0]]
        menu.click()
        for title in path.dropFirst() {
            let item = menu.menuItems[title]
            XCTAssertTrue(item.waitForExistence(timeout: 3), "menu item \(title) missing")
            if title == path.last {
                item.click()
            } else {
                item.hover()
            }
        }
    }
}
