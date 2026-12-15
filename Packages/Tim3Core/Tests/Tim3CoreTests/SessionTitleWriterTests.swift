import Foundation
import Testing
@testable import Tim3Core

@Suite struct SessionTitleWriterTests {
    private let folder = "/tmp/project"

    @Test func appendsOneCustomTitleLineThatTheReaderUses() throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let id = UUID().uuidString.lowercased()
        let file = try fixture.writeSession(id: id, folder: folder, lines: [
            Line.user("First prompt", cwd: folder),
            Line.customTitle("Old name"),
        ])
        let before = try Data(contentsOf: file)

        try SessionTitleWriter.append(title: "New name", sessionID: id, toFileAt: file.path)

        let after = try Data(contentsOf: file)
        #expect(after.prefix(before.count) == before)
        let added = String(decoding: after.dropFirst(before.count), as: UTF8.self)
        #expect(added == #"{"customTitle":"New name","sessionId":"\#(id)","type":"custom-title"}"# + "\n")
        let contents = try SessionFileReader.read(url: file, projectDirectoryName: ProjectPath.encode(folder))
        #expect(contents.title == "New name")
    }

    @Test func startsANewLineWhenTheFileDoesNotEndWithOne() throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let id = UUID().uuidString.lowercased()
        let file = try fixture.writeSession(id: id, folder: folder, lines: [Line.user("First prompt", cwd: folder)])
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(#"{"type":"assist"#.utf8))
        try handle.close()

        try SessionTitleWriter.append(title: "New name", sessionID: id, toFileAt: file.path)

        let lines = String(decoding: try Data(contentsOf: file), as: UTF8.self).split(separator: "\n")
        #expect(lines.last == #"{"customTitle":"New name","sessionId":"\#(id)","type":"custom-title"}"#)
        #expect(lines.dropLast().last == #"{"type":"assist"#)
    }

    @Test func keepsQuotesSlashesAndAccents() throws {
        let fixture = try ClaudeConfigFixture()
        defer { fixture.root.remove() }
        let id = UUID().uuidString.lowercased()
        let file = try fixture.writeSession(id: id, folder: folder, lines: [Line.user("First prompt", cwd: folder)])
        let name = #"Fix "auth" in src/app — café"#

        try SessionTitleWriter.append(title: name, sessionID: id, toFileAt: file.path)

        let contents = try SessionFileReader.read(url: file, projectDirectoryName: ProjectPath.encode(folder))
        #expect(contents.title == name)
    }

    @Test func neverCreatesAMissingFile() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let path = directory.url.appendingPathComponent("missing.jsonl").path

        #expect(throws: POSIXError.self) {
            try SessionTitleWriter.append(title: "Name", sessionID: "id", toFileAt: path)
        }
        #expect(!FileManager.default.fileExists(atPath: path))
    }
}
