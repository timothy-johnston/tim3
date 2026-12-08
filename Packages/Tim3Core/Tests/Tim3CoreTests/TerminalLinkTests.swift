import Foundation
import Testing
@testable import Tim3Core

@Suite struct TerminalLinkTests {
    @Test func resolvesPathsAgainstTheFolderAndHomeAndStripsLineNumbers() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let folder = try root.makeFolder("app")
        let home = try root.makeFolder("home")
        try FileManager.default.createDirectory(atPath: folder + "/src", withIntermediateDirectories: true)
        try Data("x".utf8).write(to: URL(fileURLWithPath: folder + "/src/main.swift"))
        try Data("x".utf8).write(to: URL(fileURLWithPath: home + "/notes.md"))
        try Data("x".utf8).write(to: URL(fileURLWithPath: folder + "/a.swift"))
        let main = URL(fileURLWithPath: folder + "/src/main.swift")

        #expect(TerminalLink.resolve("src/main.swift", folder: folder, home: home) == .file(main))
        #expect(TerminalLink.resolve("src/main.swift:42", folder: folder, home: home) == .file(main))
        #expect(TerminalLink.resolve("src/main.swift:42:7", folder: folder, home: home) == .file(main))
        #expect(TerminalLink.resolve("./src/../src/main.swift", folder: folder, home: home) == .file(main))
        #expect(TerminalLink.resolve(folder + "/src/main.swift:3", folder: "/elsewhere", home: home) == .file(main))
        #expect(TerminalLink.resolve("file://" + folder + "/src/main.swift", folder: "/elsewhere", home: home) == .file(main))
        #expect(TerminalLink.resolve("~/notes.md", folder: folder, home: home) == .file(URL(fileURLWithPath: home + "/notes.md")))
        #expect(TerminalLink.resolve("a.swift:12", folder: folder, home: home) == .file(URL(fileURLWithPath: folder + "/a.swift")))
        #expect(TerminalLink.resolve("src/missing.swift:4", folder: folder, home: home) == .none)
    }

    @Test func sendsWebLinksToTheBrowserAndAsksForOtherSchemes() {
        #expect(TerminalLink.resolve("https://example.com/a?b=1", folder: "/x") == .web(URL(string: "https://example.com/a?b=1")!))
        #expect(TerminalLink.resolve("mailto:someone@example.com", folder: "/x") == .web(URL(string: "mailto:someone@example.com")!))
        #expect(TerminalLink.resolve("https:relative", folder: "/x") == .none)
        #expect(TerminalLink.resolve("mailto:", folder: "/x") == .none)
        #expect(TerminalLink.resolve("file://remote.host/etc/hosts", folder: "/x") == .none)
        #expect(TerminalLink.resolve("vscode://file/x", folder: "/x") == .confirm(URL(string: "vscode://file/x")!))
    }

    @Test func refusesHiddenAndControlCharacters() {
        #expect(TerminalLink.resolve("https://example.com/\u{202E}gpj.exe", folder: "/x") == .none)
        #expect(TerminalLink.resolve("https://example.com/\nx", folder: "/x") == .none)
        #expect(TerminalLink.resolve("", folder: "/x") == .none)
    }
}
