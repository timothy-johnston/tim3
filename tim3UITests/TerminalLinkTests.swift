import XCTest

final class TerminalLinkTests: Tim3TestCase {
    override func prepareEnvironment() throws {
        let auth = folder("alpha") + "/src/auth"
        try FileManager.default.createDirectory(atPath: auth, withIntermediateDirectories: true)
        try "export {}\n".write(toFile: auth + "/redirect.ts", atomically: true, encoding: .utf8)
    }

    private var openLog: [String] {
        let text = (try? String(contentsOfFile: path("logs/open.log"), encoding: .utf8)) ?? ""
        return text.split(separator: "\n").map(String.init)
    }

    private func screenHasLine(_ line: String) -> Bool {
        screenText.split(separator: "\n").contains { $0.trimmingCharacters(in: .whitespaces) == line }
    }

    private func commandClickFirstLine() {
        let point = terminal.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 40, dy: 20))
        point.hover()
        XCUIElement.perform(withKeyModifiers: .command) {
            point.click()
        }
    }

    func testCommandClickOpensAPathFromTheSessionFolderAndSelectsItInTheFilesPane() {
        launch()
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(Self.loginBug)") })
        chooseMenuItem(["View", "Show Session Files"])
        let listed = app.descendants(matching: .any)["file-src/auth/redirect.ts"]
        XCTAssertTrue(listed.waitForExistence(timeout: 5))

        terminal.click()
        app.typeText("show src/auth/redirect.ts:12:3\n")
        XCTAssertTrue(waitUntil { self.screenHasLine("src/auth/redirect.ts:12:3") }, screenText)
        commandClickFirstLine()

        XCTAssertTrue(waitUntil { self.openLog == ["open \(self.folder("alpha"))/src/auth/redirect.ts"] }, "\(openLog)")
        let listedRow = app.outlineRows.containing(.staticText, identifier: "file-src/auth/redirect.ts").firstMatch
        XCTAssertTrue(waitUntil { listedRow.isSelected })
    }

    func testCommandClickSendsWebLinksToTheBrowser() {
        launch()
        resume(Self.loginBug)
        XCTAssertTrue(waitUntil { self.screenText.contains("stand-in claude session \(Self.loginBug)") })

        terminal.click()
        app.typeText("show https://example.com/tim3-docs\n")
        XCTAssertTrue(waitUntil { self.screenHasLine("https://example.com/tim3-docs") }, screenText)
        commandClickFirstLine()

        XCTAssertTrue(waitUntil { self.openLog == ["open https://example.com/tim3-docs"] }, "\(openLog)")
    }
}
