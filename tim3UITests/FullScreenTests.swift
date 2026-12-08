import XCTest

final class FullScreenTests: Tim3TestCase {
    func testFullScreenHidesTheToolbarSoTheTerminalReachesTheTop() {
        launch()
        resume(Self.loginBug)
        let window = app.windows.firstMatch
        let windowed = window.frame
        window.buttons[XCUIIdentifierFullScreenWindow].click()
        XCTAssertTrue(waitUntil { window.frame.height > windowed.height })
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).hover()
        XCTAssertTrue(waitUntil { abs(self.terminal.frame.minY - window.frame.minY) < 2 },
                      "terminal starts at \(terminal.frame.minY), window at \(window.frame.minY)")
        checkpoint("33-full-screen")
    }
}
