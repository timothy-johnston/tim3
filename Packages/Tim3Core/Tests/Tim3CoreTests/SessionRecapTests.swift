import Foundation
import Testing
@testable import Tim3Core

@Suite struct SessionRecapTests {
    private func read(_ lines: [String]) throws -> SessionRecap {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let file = try fixture.writeSession(folder: "/tmp/project", lines: lines)
        return try SessionRecapReader.read(url: file)
    }

    private static func recap(_ text: String, _ timestamp: String) -> String {
        Line.json([
            "type": "system", "subtype": "away_summary", "content": text, "isMeta": false, "timestamp": timestamp,
        ])
    }

    @Test func readsTheLatestRecapPromptAndReply() throws {
        let recap = try read([
            Self.recap("Old recap. (turn off recaps in /config)", "2026-12-01T10:00:00.000Z"),
            Line.user("First", cwd: "/tmp/project"),
            Line.assistant("Old reply", cwd: "/tmp/project"),
            Line.lastPrompt("First"),
            Line.user("Second", cwd: "/tmp/project"),
            Line.assistant("New   reply\nwith lines", cwd: "/tmp/project"),
            Self.recap("New recap. (turn off recaps in /config)", "2026-12-02T10:00:00.000Z"),
            Line.lastPrompt("Second"),
            Line.json(["type": "cost-state", "sessionId": "s"]),
        ])
        #expect(recap.recap == "New recap.")
        #expect(recap.recapAt == ISO8601DateFormatter().date(from: "2026-12-02T10:00:00Z"))
        #expect(recap.lastPrompt == "Second")
        #expect(recap.lastReply == "New reply with lines")
    }

    @Test func skipsToolOnlyAndSubagentReplies() throws {
        let toolOnly = Line.json([
            "type": "assistant",
            "message": ["role": "assistant", "content": [["type": "tool_use", "id": "t", "name": "Read", "input": [:]]]],
        ])
        let subagent = Line.stamped(Line.assistant("Sub", cwd: "/tmp/project"), "2026-12-01T10:00:00.000Z", ["isSidechain": true])
        let recap = try read([Line.assistant("Real reply", cwd: "/tmp/project"), toolOnly, subagent])
        #expect(recap.lastReply == "Real reply")
        #expect(recap.recap == nil)
        #expect(recap.lastPrompt == nil)
    }

    @Test func aFileWithNoMessagesHasAnEmptyRecap() throws {
        #expect(try read([Line.json(["type": "permission-mode", "permissionMode": "default"])]).isEmpty)
    }
}
