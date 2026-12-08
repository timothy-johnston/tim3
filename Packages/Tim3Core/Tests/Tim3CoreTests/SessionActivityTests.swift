import Foundation
import Testing
@testable import Tim3Core

@Suite struct SessionActivityTests {
    private func use(_ calls: [(id: String, name: String, path: String)], at time: String) -> String {
        let blocks: [[String: Any]] = calls.map { call in
            ["type": "tool_use", "id": call.id, "name": call.name, "input": ["file_path": call.path]]
        }
        return Line.json(["type": "assistant", "timestamp": time, "message": ["role": "assistant", "content": blocks]])
    }

    private func result(_ ids: [String], errors: Set<String> = [], at time: String) -> String {
        let blocks: [[String: Any]] = ids.map { id in
            var block: [String: Any] = ["type": "tool_result", "tool_use_id": id, "content": "done"]
            if errors.contains(id) { block["is_error"] = true }
            return block
        }
        return Line.json(["type": "user", "timestamp": time, "message": ["role": "user", "content": blocks]])
    }

    private func write(_ lines: [String], to url: URL, newline: Bool = true) throws {
        try Data((lines.joined(separator: "\n") + (newline ? "\n" : "")).utf8).write(to: url)
    }

    private func append(_ text: String, to url: URL) throws {
        let handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(text.utf8))
        try handle.close()
    }

    @Test func countsFinishedFileCallsAndSkipsFailedOnes() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let file = root.url.appendingPathComponent("s.jsonl")
        try write([
            use([("r1", "Read", "/p/a.swift")], at: "2026-12-07T10:00:00.000Z"),
            result(["r1"], at: "2026-12-07T10:00:01.000Z"),
            use([("e1", "Edit", "/p/b.swift"), ("w1", "Write", "/p/c.swift")], at: "2026-12-07T10:01:00.000Z"),
            result(["e1", "w1"], errors: ["w1"], at: "2026-12-07T10:01:02.000Z"),
            use([("x1", "Bash", "/p/ignored.sh"), ("r2", "Read", "relative/d.swift")], at: "2026-12-07T10:02:00.000Z"),
            result(["x1", "r2"], at: "2026-12-07T10:02:01.000Z"),
            use([("e2", "Edit", "/p/./b.swift")], at: "2026-12-07T10:03:00.000Z"),
            result(["e2"], at: "2026-12-07T10:03:05Z"),
            use([("e3", "Edit", "/p/never-finished.swift")], at: "2026-12-07T10:04:00.000Z"),
        ], to: file)

        var reader = SessionActivityReader()
        #expect(try reader.update(from: file))

        #expect(reader.activity.changed.map(\.path) == ["/p/b.swift"])
        #expect(reader.activity.changed.first?.edits == 2)
        #expect(reader.activity.read.map(\.path) == ["/p/a.swift"])
        let fiveSeconds = try Date.ISO8601FormatStyle().parse("2026-12-07T10:03:05Z")
        #expect(reader.activity.changed.first?.lastTouched == fiveSeconds)
    }

    @Test func readsOnlyNewCompleteLines() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let file = root.url.appendingPathComponent("s.jsonl")
        try write([use([("e1", "Edit", "/p/a.swift")], at: "2026-12-07T10:00:00.000Z")], to: file)
        var reader = SessionActivityReader()
        #expect(try reader.update(from: file) == false)
        #expect(reader.activity.files.isEmpty)

        let finished = result(["e1"], at: "2026-12-07T10:00:01.000Z")
        try append(String(finished.prefix(20)), to: file)
        #expect(try reader.update(from: file) == false)
        try append(String(finished.dropFirst(20)) + "\n", to: file)
        #expect(try reader.update(from: file))

        #expect(reader.activity.changed.map(\.path) == ["/p/a.swift"])
        #expect(try reader.update(from: file) == false)
        #expect(reader.activity.changed.first?.edits == 1)
    }

    @Test func startsOverWhenTheFileShrinks() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let file = root.url.appendingPathComponent("s.jsonl")
        try write([
            use([("e1", "Edit", "/p/a.swift")], at: "2026-12-07T10:00:00.000Z"),
            result(["e1"], at: "2026-12-07T10:00:01.000Z"),
        ], to: file)
        var reader = SessionActivityReader()
        try reader.update(from: file)

        try write([use([("r1", "Read", "/p/b.swift")], at: "2026-12-07T11:00:00.000Z")], to: file)
        try reader.update(from: file)

        #expect(reader.activity.files.isEmpty)
    }
}

@Suite struct GitStatusTests {
    @Test func parsesPorcelainPathsAndSkipsRenameSources() {
        let output = Data("M  a.swift\0?? new/\0R  b.swift\0old.swift\0 M c d.swift\0".utf8)
        #expect(GitStatus.parse(output) == ["a.swift", "new/", "b.swift", "c d.swift"])
    }

    @Test func listsChangedFilesOfTheWholeRepositoryAsAbsolutePaths() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let repo = RealPath.resolve(try root.makeFolder("repo"))
        let sub = repo + "/sub"
        try FileManager.default.createDirectory(atPath: sub, withIntermediateDirectories: true)
        try Data("one\n".utf8).write(to: URL(fileURLWithPath: repo + "/tracked.txt"))
        try git(repo, ["init", "-q"])
        try git(repo, ["add", "tracked.txt"])
        try git(repo, ["-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false",
                       "-c", "core.hooksPath=/dev/null", "commit", "-q", "-m", "first"])
        try Data("two\n".utf8).write(to: URL(fileURLWithPath: repo + "/tracked.txt"))
        try Data("new\n".utf8).write(to: URL(fileURLWithPath: sub + "/new.txt"))

        #expect(Set(GitStatus.changedFiles(in: sub) ?? []) == [repo + "/tracked.txt", repo + "/sub/new.txt"])
    }

    @Test func aFolderOutsideARepositoryHasNoStatus() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        #expect(GitStatus.changedFiles(in: try root.makeFolder("plain")) == nil)
    }

    private func git(_ folder: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", folder] + arguments
        try process.run()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
    }
}

@Suite struct SafeFileTests {
    @Test func opensPlainFilesAndFolders() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let folder = try root.makeFolder("src")
        let file = URL(fileURLWithPath: folder + "/main.swift")
        try Data("let x = 1\n".utf8).write(to: file)
        #expect(SafeFile.canOpen(file))
        #expect(SafeFile.canOpen(URL(fileURLWithPath: folder, isDirectory: true)))
    }

    @Test func refusesScriptsExecutablesAppsAndMissingFiles() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let folder = try root.makeFolder("bin")
        let executable = URL(fileURLWithPath: folder + "/tool")
        try Data("echo hi\n".utf8).write(to: executable)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
        let command = URL(fileURLWithPath: folder + "/run.command")
        try Data("echo hi\n".utf8).write(to: command)
        let script = URL(fileURLWithPath: folder + "/build.sh")
        try Data("echo hi\n".utf8).write(to: script)
        let app = try root.makeFolder("Thing.app")

        #expect(!SafeFile.canOpen(executable))
        #expect(!SafeFile.canOpen(command))
        #expect(!SafeFile.canOpen(script))
        #expect(!SafeFile.canOpen(URL(fileURLWithPath: app, isDirectory: true)))
        #expect(!SafeFile.canOpen(URL(fileURLWithPath: folder + "/missing.txt")))
        #expect(!SafeFile.canOpen(URL(string: "https://example.com")!))
    }
}

@Suite struct RelativePathTests {
    @Test func showsPathsInsideTheFolderRelativeAndOthersFromHome() {
        #expect(ProjectPath.relative("/code/app/src/a.swift", to: "/code/app", home: "/Users/t") == "src/a.swift")
        #expect(ProjectPath.relative("/code/application/a.swift", to: "/code/app", home: "/Users/t") == "/code/application/a.swift")
        #expect(ProjectPath.relative("/Users/t/notes.md", to: "/code/app", home: "/Users/t") == "~/notes.md")
    }
}
