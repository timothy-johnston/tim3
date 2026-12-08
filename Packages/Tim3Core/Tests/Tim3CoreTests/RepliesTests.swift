import Foundation
import Testing
@testable import Tim3Core

@Suite struct RepliesTests {
    private func reply(stop: String, sidechain: Bool = false) -> String {
        Line.json([
            "type": "assistant",
            "isSidechain": sidechain,
            "message": ["role": "assistant", "stop_reason": stop, "content": [["type": "text", "text": "end_turn"]]],
        ])
    }

    private func prompt() -> String {
        Line.json(["type": "user", "message": ["role": "user", "content": "say end_turn"]])
    }

    private func append(_ lines: [String], to url: URL, newline: Bool = true) throws {
        let text = lines.joined(separator: "\n") + (newline ? "\n" : "")
        if !FileManager.default.fileExists(atPath: url.path) {
            try Data().write(to: url)
        }
        let handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(text.utf8))
        try handle.close()
    }

    @Test func seesOnlyRepliesWrittenAfterItStarts() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let file = root.url.appendingPathComponent("s.jsonl")
        try append([prompt(), reply(stop: "end_turn")], to: file)

        var reader = ReplyReader(startingAtEndOf: file.path)
        #expect(try !reader.update(from: file))

        try append([prompt(), reply(stop: "tool_use")], to: file)
        #expect(try !reader.update(from: file))

        try append([reply(stop: "end_turn")], to: file)
        #expect(try reader.update(from: file))
        #expect(try !reader.update(from: file))
    }

    @Test func skipsSubagentRepliesAndWaitsForWholeLines() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let file = root.url.appendingPathComponent("s.jsonl")
        var reader = ReplyReader(startingAtEndOf: nil)

        try append([reply(stop: "end_turn", sidechain: true)], to: file)
        #expect(try !reader.update(from: file))

        try append([reply(stop: "end_turn")], to: file, newline: false)
        #expect(try !reader.update(from: file))
        try append([""], to: file, newline: false)
        try append([""], to: file)
        #expect(try reader.update(from: file))
    }

    @Test func aShorterFileStartsOverFromItsEnd() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let file = root.url.appendingPathComponent("s.jsonl")
        try append([prompt(), prompt(), prompt()], to: file)
        var reader = ReplyReader(startingAtEndOf: file.path)

        try Data((reply(stop: "end_turn") + "\n").utf8).write(to: file)
        #expect(try !reader.update(from: file))

        try append([reply(stop: "end_turn")], to: file)
        #expect(try reader.update(from: file))
    }

    @Test func theTrackerReportsWatchedSessionsByFileName() async throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let known = root.url.appendingPathComponent("a.jsonl")
        let fresh = root.url.appendingPathComponent("b.jsonl")
        let other = root.url.appendingPathComponent("c.jsonl")
        try append([reply(stop: "end_turn")], to: known)

        let tracker = ReplyTracker()
        await tracker.watch(["a", "b"], knownFiles: ["a": known.path])
        try append([prompt()], to: known)
        try append([reply(stop: "end_turn")], to: fresh)
        try append([reply(stop: "end_turn")], to: other)

        let paths = [known.path, fresh.path, other.path, root.url.appendingPathComponent("a").path]
        #expect(await tracker.sessionsWithNewReplies(in: paths) == ["b"])

        try append([reply(stop: "end_turn")], to: known)
        await tracker.watch(["a"], knownFiles: [:])
        try append([reply(stop: "end_turn")], to: fresh)
        #expect(await tracker.sessionsWithNewReplies(in: paths) == ["a"])
    }
}
