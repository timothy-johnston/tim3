import Foundation
import Testing
@testable import Tim3Core

@Suite struct ClaudeCommandTests {
    @Test func newSessionTypesClaude() {
        #expect(ClaudeCommand.newSession() == "claude\n")
    }

    @Test func resumeTypesTheSessionID() {
        let id = "fa0c1681-6154-438d-9a03-463f64a6510c"
        #expect(ClaudeCommand.resume(sessionID: id) == "claude --resume \(id)\n")
    }

    @Test(arguments: [
        "x; rm -rf ~",
        "fa0c1681-6154-438d-9a03-463f64a6510c; ls",
        "fa0c1681-6154-438d-9a03-463f64a6510",
        "fa0c16816154438d9a03463f64a6510c",
        "",
    ])
    func resumeRejectsAnythingButAUUID(_ value: String) {
        #expect(ClaudeCommand.resume(sessionID: value) == nil)
    }
}

@Suite struct ProjectPathTests {
    @Test func encodesLikeClaudeCode() {
        #expect(ProjectPath.encode("/Users/tim/acme/.claude/worktrees") == "-Users-tim-acme--claude-worktrees")
        #expect(ProjectPath.encode("/Users/tim/side-projects/tim3") == "-Users-tim-side-projects-tim3")
        #expect(ProjectPath.encode("/tmp/café") == "-tmp-caf-")
    }

    @Test func abbreviatesHome() {
        #expect(ProjectPath.abbreviate("/Users/tim/code", home: "/Users/tim") == "~/code")
        #expect(ProjectPath.abbreviate("/Users/tim", home: "/Users/tim") == "~")
        #expect(ProjectPath.abbreviate("/Users/timothy", home: "/Users/tim") == "/Users/timothy")
    }

    @Test func displayNameIsTheLastComponent() {
        #expect(ProjectPath.displayName("/Users/tim/acme-client") == "acme-client")
        #expect(ProjectPath.displayName("/") == "/")
    }
}

@Suite struct RelativeTimeTests {
    private let now = Date(timeIntervalSince1970: 1_780_000_000)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    @Test func shortForms() {
        #expect(RelativeTime.short(now.addingTimeInterval(-30), now: now, calendar: calendar) == "now")
        #expect(RelativeTime.short(now.addingTimeInterval(-300), now: now, calendar: calendar) == "5m")
        #expect(RelativeTime.short(now.addingTimeInterval(-3 * 3600), now: now, calendar: calendar) == "3h")
        #expect(RelativeTime.short(now.addingTimeInterval(-2 * 86_400), now: now, calendar: calendar) == "2d")
        #expect(RelativeTime.short(now.addingTimeInterval(60), now: now, calendar: calendar) == "now")
    }

    @Test func olderDatesShowTheDay() {
        let date = now.addingTimeInterval(-20 * 86_400)
        #expect(RelativeTime.short(date, now: now, calendar: calendar) == "May 8")
        let lastYear = now.addingTimeInterval(-400 * 86_400)
        #expect(RelativeTime.short(lastYear, now: now, calendar: calendar) == "Apr 23, 2025")
    }
}

@Suite struct SettingsTests {
    @Test func roundTrips() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let store = SettingsStore(supportDirectory: root.url.appendingPathComponent("support"))
        let settings = Tim3Settings(
            appearance: .dark,
            terminalTheme: .tokyoNight,
            sessionNames: ["a": "Alpha"],
            collapsedFolders: ["/x", "/y"],
            lastFolder: "/z",
            defaultFolder: "/d",
            claudeFolder: "/c",
            openTerminals: [
                OpenTerminal(folder: "/x", sessionID: "a", isSelected: false),
                OpenTerminal(folder: "/y", sessionID: nil, isSelected: true),
            ],
            pinnedSessions: ["a"],
            archivedSessions: ["b", "c"],
            expandedArchives: ["/x"],
            pinnedCollapsed: true,
            showsSessionFiles: true,
            asksBeforeStopping: false
        )

        try store.save(settings)

        #expect(store.load() == settings)
    }

    @Test func missingFileGivesDefaults() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        #expect(SettingsStore(supportDirectory: root.url).load() == Tim3Settings())
    }

    @Test func corruptFileGivesDefaults() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let store = SettingsStore(supportDirectory: root.url)
        try Data("{not json".utf8).write(to: store.fileURL)
        #expect(store.load() == Tim3Settings())
    }

    @Test func unknownValueResetsOnlyThatField() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let store = SettingsStore(supportDirectory: root.url)
        try Data(#"{"appearance":"dark","terminalTheme":"neon","sessionNames":{"a":"Alpha"}}"#.utf8)
            .write(to: store.fileURL)

        let settings = store.load()

        #expect(settings.appearance == .dark)
        #expect(settings.terminalTheme == .tim3)
        #expect(settings.sessionNames == ["a": "Alpha"])
    }
}

@Suite struct GhosttyConfigPlanTests {
    private func inputs(_ theme: TerminalTheme, testShell: String? = nil) -> GhosttyConfigPlan.Inputs {
        GhosttyConfigPlan.Inputs(
            theme: theme,
            tim3LightTheme: URL(fileURLWithPath: "/app/Themes/tim3-light"),
            tim3DarkTheme: URL(fileURLWithPath: "/app/Themes/tim3-dark"),
            bundledThemesDirectory: URL(fileURLWithPath: "/app/ghostty/themes"),
            generatedDirectory: URL(fileURLWithPath: "/support/ghostty"),
            testShell: testShell
        )
    }

    private let base = URL(fileURLWithPath: "/support/ghostty/base.ghostty")

    @Test func tim3ThemeLoadsUnderTheUserConfig() {
        let plan = GhosttyConfigPlan(inputs(.tim3))
        #expect(plan.steps == [.file(base), .userDefaultFiles])
        #expect(plan.generatedFiles[base]?.contains("theme = light:/app/Themes/tim3-light,dark:/app/Themes/tim3-dark") == true)
    }

    @Test func curatedThemeLoadsOverTheUserConfig() {
        let plan = GhosttyConfigPlan(inputs(.catppuccinMocha))
        #expect(plan.steps == [
            .file(base),
            .userDefaultFiles,
            .file(URL(fileURLWithPath: "/app/ghostty/themes/Catppuccin Mocha")),
        ])
        #expect(plan.generatedFiles[base]?.contains("theme =") == false)
    }

    @Test func ghosttyModeUsesOnlyTheUserConfig() {
        let plan = GhosttyConfigPlan(inputs(.ghostty))
        #expect(plan.steps == [.file(base), .userDefaultFiles])
        #expect(plan.generatedFiles[base]?.contains("theme =") == false)
    }

    @Test func testShellLoadsLast() {
        let plan = GhosttyConfigPlan(inputs(.tim3, testShell: "/t/test-shell"))
        let testFile = URL(fileURLWithPath: "/support/ghostty/test.ghostty")
        #expect(plan.steps.last == .file(testFile))
        #expect(plan.generatedFiles[testFile]?.hasPrefix("command = /t/test-shell\n") == true)
    }
}

@Suite struct ClaudeProcessRecordTests {
    @Test func loadsTheSessionForAPid() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let sessions = root.url.appendingPathComponent("sessions", isDirectory: true)
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        let id = "44444444-4444-4444-8444-444444444444"
        try Data(#"{"pid":4242,"sessionId":"\#(id)","cwd":"/tmp","status":"idle"}"#.utf8)
            .write(to: sessions.appendingPathComponent("4242.json"))

        #expect(ClaudeProcessRecord.load(pid: 4242, claudeConfigDirectory: root.url)?.sessionId == id)
        #expect(ClaudeProcessRecord.load(pid: 4243, claudeConfigDirectory: root.url) == nil)
    }

    @Test func rejectsABadSessionID() throws {
        let root = try TemporaryDirectory()
        defer { root.remove() }
        let sessions = root.url.appendingPathComponent("sessions", isDirectory: true)
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        try Data(#"{"pid":7,"sessionId":"x; ls"}"#.utf8).write(to: sessions.appendingPathComponent("7.json"))

        #expect(ClaudeProcessRecord.load(pid: 7, claudeConfigDirectory: root.url) == nil)
    }
}
