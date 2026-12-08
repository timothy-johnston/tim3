import Foundation
import Testing
@testable import Tim3Core

@Suite struct SessionIndexTests {
    @Test func listsSessionsAndHidesTheOnesThatCannotOpen() async throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let project = try fixture.root.makeFolder("project")
        let good = "11111111-1111-4111-8111-111111111111"
        try fixture.writeSession(id: good, folder: project, lines: [Line.user("Hello", cwd: project)])
        try fixture.writeSession(folder: project, lines: [Line.user("Headless", cwd: project, entrypoint: "sdk-cli")])
        try fixture.writeSession(folder: project, lines: [Line.attachment(cwd: project)])
        try fixture.writeSession(
            folder: "/tmp/tim3-missing-\(UUID().uuidString)",
            lines: [Line.user("Gone", cwd: "/tmp/tim3-missing")]
        )
        try fixture.writeSession(id: "not-a-uuid", folder: project, lines: [Line.user("Bad name", cwd: project)])
        let subagents = fixture.configDirectory
            .appendingPathComponent("projects/\(ProjectPath.encode(project))/\(good)/subagents", isDirectory: true)
        try FileManager.default.createDirectory(at: subagents, withIntermediateDirectories: true)
        try Data(Line.user("Sub", cwd: project).utf8)
            .write(to: subagents.appendingPathComponent("22222222-2222-4222-8222-222222222222.jsonl"))

        let sessions = await SessionIndex(claudeConfigDirectory: fixture.configDirectory).refresh()

        #expect(sessions.map(\.id) == [good])
        #expect(sessions.first?.title == "Hello")
        #expect(sessions.first?.folder == project)
    }

    @Test func lastActivityIsTheLastMessageTimeAndFallsBackToTheFileTime() async throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let project = try fixture.root.makeFolder("project")
        let stamped = "11111111-1111-4111-8111-111111111111"
        let plain = "22222222-2222-4222-8222-222222222222"
        let fileTime = Date(timeIntervalSinceReferenceDate: 800_000_000)
        try fixture.writeSession(
            id: stamped,
            folder: project,
            lines: [Line.stamped(Line.user("Stamped", cwd: project), "2026-12-01T10:00:00.000Z"), Line.lastPrompt("x")],
            modified: Date()
        )
        try fixture.writeSession(id: plain, folder: project, lines: [Line.user("Plain", cwd: project)], modified: fileTime)

        let sessions = await SessionIndex(claudeConfigDirectory: fixture.configDirectory).refresh()
        let activity = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0.lastActivity) })

        #expect(activity[stamped] == ISO8601DateFormatter().date(from: "2026-12-01T10:00:00Z"))
        #expect(activity[plain] == fileTime)
    }

    @Test func showsT3CodeSessions() async throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let project = try fixture.root.makeFolder("project")
        try fixture.writeSession(folder: project, lines: [Line.user("From T3", cwd: project, entrypoint: "t3-code")])

        let sessions = await SessionIndex(claudeConfigDirectory: fixture.configDirectory).refresh()

        #expect(sessions.map(\.title) == ["From T3"])
    }

    @Test func rereadsAFileWhenItChanges() async throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let project = try fixture.root.makeFolder("project")
        let id = "33333333-3333-4333-8333-333333333333"
        let old = Date(timeIntervalSinceNow: -3600)
        try fixture.writeSession(id: id, folder: project, lines: [Line.user("Before", cwd: project)], modified: old)
        let index = SessionIndex(claudeConfigDirectory: fixture.configDirectory)
        #expect(await index.refresh().first?.title == "Before")

        try fixture.writeSession(
            id: id,
            folder: project,
            lines: [Line.user("Before", cwd: project), Line.aiTitle("After")],
            modified: Date()
        )

        #expect(await index.refresh().first?.title == "After")
    }

    @Test func missingProjectsDirectoryGivesNoSessions() async throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        #expect(await SessionIndex(claudeConfigDirectory: root.url).refresh().isEmpty)
    }

    @Test func updateRereadsAChangedFileAndReportsNoChangeOtherwise() async throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let project = try fixture.root.makeFolder("project")
        let id = "99999999-9999-4999-8999-999999999999"
        let file = try fixture.writeSession(
            id: id,
            folder: project,
            lines: [Line.user("Before", cwd: project)],
            modified: Date(timeIntervalSinceNow: -60)
        )
        let index = SessionIndex(claudeConfigDirectory: fixture.configDirectory)
        _ = await index.refresh()
        let path = RealPath.resolve(file.path)

        #expect(await index.update(paths: [path]) == nil)
        #expect(await index.update(paths: ["/somewhere/else.jsonl"]) == nil)

        try fixture.writeSession(id: id, folder: project, lines: [Line.user("Before", cwd: project), Line.aiTitle("After")])

        #expect(await index.update(paths: [path])?.first?.title == "After")
    }

    @Test func updateDropsADeletedFile() async throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let project = try fixture.root.makeFolder("project")
        let file = try fixture.writeSession(folder: project, lines: [Line.user("Doomed", cwd: project)])
        let index = SessionIndex(claudeConfigDirectory: fixture.configDirectory)
        #expect(await index.refresh().count == 1)

        try FileManager.default.removeItem(at: file)

        #expect(await index.update(paths: [RealPath.resolve(file.path)])?.isEmpty == true)
    }

    @Test func updateScansANewProjectFolderAndDropsARemovedOne() async throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let index = SessionIndex(claudeConfigDirectory: fixture.configDirectory)
        #expect(await index.refresh().isEmpty)
        let project = try fixture.root.makeFolder("project")
        let file = try fixture.writeSession(folder: project, lines: [Line.user("New project", cwd: project)])
        let directory = RealPath.resolve(file.deletingLastPathComponent().path)

        #expect(await index.update(paths: [directory])?.map(\.title) == ["New project"])

        try FileManager.default.removeItem(atPath: directory)

        #expect(await index.update(paths: [directory])?.isEmpty == true)
    }

    @Test func updateIgnoresSubagentFiles() async throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let project = try fixture.root.makeFolder("project")
        let file = try fixture.writeSession(folder: project, lines: [Line.user("Main", cwd: project)])
        let index = SessionIndex(claudeConfigDirectory: fixture.configDirectory)
        _ = await index.refresh()
        let subagent = RealPath.resolve(file.deletingLastPathComponent().path)
            + "/x/subagents/22222222-2222-4222-8222-222222222222.jsonl"

        #expect(await index.update(paths: [subagent]) == nil)
    }
}
