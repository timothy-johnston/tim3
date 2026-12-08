import Foundation
import Testing
@testable import Tim3Core

@Suite struct TerminalRestoreTests {
    private let listedID = "11111111-1111-4111-8111-111111111111"
    private let unlistedID = "22222222-2222-4222-8222-222222222222"

    @Test func resumesListedSessionsAndStartsNewOnesInOrder() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let alpha = try root.makeFolder("alpha")
        let beta = try root.makeFolder("beta")
        let sessions = [listedID: SessionSummary(id: listedID, folder: alpha, title: "A", lastActivity: Date(), filePath: "")]

        let launches = TerminalRestore.launches(
            [
                OpenTerminal(folder: beta, sessionID: unlistedID, isSelected: false),
                OpenTerminal(folder: alpha, sessionID: listedID, isSelected: true),
                OpenTerminal(folder: beta, sessionID: nil, isSelected: false),
            ],
            sessions: sessions
        )

        #expect(launches == [
            TerminalLaunch(folder: beta, input: "claude\n", sessionID: nil, isSelected: false),
            TerminalLaunch(folder: alpha, input: "claude --resume \(listedID)\n", sessionID: listedID, isSelected: true),
            TerminalLaunch(folder: beta, input: "claude\n", sessionID: nil, isSelected: false),
        ])
    }

    @Test func skipsMissingFoldersAndASecondTerminalForTheSameSession() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let alpha = try root.makeFolder("alpha")
        let missing = root.url.appendingPathComponent("missing").path
        let sessions = [listedID: SessionSummary(id: listedID, folder: alpha, title: "A", lastActivity: Date(), filePath: "")]

        let launches = TerminalRestore.launches(
            [
                OpenTerminal(folder: alpha, sessionID: listedID, isSelected: false),
                OpenTerminal(folder: missing, sessionID: nil, isSelected: false),
                OpenTerminal(folder: alpha, sessionID: listedID, isSelected: true),
            ],
            sessions: sessions
        )

        #expect(launches.map(\.sessionID) == [listedID])
    }

    @Test func anIDThatIsNotAUUIDIsNeverTyped() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let alpha = try root.makeFolder("alpha")
        let badID = "x; rm -rf ~"
        let sessions = [badID: SessionSummary(id: badID, folder: alpha, title: "A", lastActivity: Date(), filePath: "")]

        let launches = TerminalRestore.launches([OpenTerminal(folder: alpha, sessionID: badID, isSelected: false)], sessions: sessions)

        #expect(launches == [TerminalLaunch(folder: alpha, input: "claude\n", sessionID: nil, isSelected: false)])
    }
}
