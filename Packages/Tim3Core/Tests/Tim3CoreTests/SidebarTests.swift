import Foundation
import Testing
@testable import Tim3Core

@Suite struct SidebarTests {
    private let now = Date()

    private func session(_ id: String, _ folder: String, _ title: String, ago: TimeInterval) -> SessionSummary {
        SessionSummary(id: id, folder: folder, title: title, lastActivity: now.addingTimeInterval(-ago), filePath: "")
    }

    private func visible(
        _ content: SidebarContent,
        collapsed: Set<String> = [],
        pinnedCollapsed: Bool = false,
        expanded: Set<String> = []
    ) -> [RowID] {
        content.visibleRows(collapsedFolders: collapsed, pinnedCollapsed: pinnedCollapsed, expandedArchives: expanded)
            .map(\.id)
    }

    @Test func groupsByFolderNewestFirst() {
        let content = SidebarContent(
            sessions: [
                session("a", "/p/one", "A", ago: 300),
                session("b", "/p/two", "B", ago: 60),
                session("c", "/p/one", "C", ago: 10),
                session("d", "/p/three", "D", ago: 9000),
            ],
            terminals: [],
            settings: Tim3Settings()
        )

        #expect(content.groups.map(\.folder) == ["/p/one", "/p/two", "/p/three"])
        #expect(content.groups[0].rows.map(\.id) == [.session("c"), .session("a")])
    }

    @Test func tim3NameWinsAndIsMarked() {
        let content = SidebarContent(
            sessions: [session("a", "/p", "Claude title", ago: 5)],
            terminals: [],
            settings: Tim3Settings(sessionNames: ["a": "My name"])
        )

        let row = content.row(.session("a"))
        #expect(row?.title == "My name")
        #expect(row?.isRenamed == true)
    }

    @Test func boundTerminalMarksItsSessionRunning() {
        let terminal = LiveTerminal(id: UUID(), folder: "/p", sessionID: "a", createdAt: now)
        let content = SidebarContent(
            sessions: [session("a", "/p", "A", ago: 500), session("b", "/p", "B", ago: 5)],
            terminals: [terminal],
            settings: Tim3Settings()
        )

        #expect(content.rowID(forTerminal: terminal.id) == .session("a"))
        #expect(content.row(.session("a"))?.isRunning == true)
        #expect(content.row(.session("b"))?.isRunning == false)
        #expect(content.groups[0].rows.count == 2)
    }

    @Test func unboundTerminalIsANewSessionRowAtTheTop() {
        let fresh = LiveTerminal(id: UUID(), folder: "/new", sessionID: nil, createdAt: now)
        let unlisted = LiveTerminal(id: UUID(), folder: "/p", sessionID: "not-yet-listed", createdAt: now.addingTimeInterval(-1))
        let content = SidebarContent(
            sessions: [session("a", "/p", "A", ago: 60)],
            terminals: [fresh, unlisted],
            settings: Tim3Settings()
        )

        #expect(content.groups.map(\.folder) == ["/new", "/p"])
        #expect(content.rowID(forTerminal: fresh.id) == .terminal(fresh.id))
        #expect(content.rowID(forTerminal: unlisted.id) == .terminal(unlisted.id))
        #expect(content.groups[1].rows.map(\.title) == [SidebarContent.newSessionTitle, "A"])
    }

    @Test func visibleRowsSkipCollapsedFolders() {
        let content = SidebarContent(
            sessions: [session("a", "/p/one", "A", ago: 10), session("b", "/p/two", "B", ago: 20)],
            terminals: [],
            settings: Tim3Settings()
        )

        #expect(visible(content, collapsed: ["/p/one"]) == [.session("b")])
    }

    @Test func pinnedSessionsLeaveTheirFolderForThePinnedSectionNewestFirst() {
        let content = SidebarContent(
            sessions: [
                session("a", "/p/one", "A", ago: 300),
                session("b", "/p/one", "B", ago: 60),
                session("c", "/p/two", "C", ago: 10),
                session("d", "/p/three", "D", ago: 9000),
            ],
            terminals: [],
            settings: Tim3Settings(pinnedSessions: ["a", "c", "gone"])
        )

        #expect(content.pinned.map(\.id) == [.session("c"), .session("a")])
        #expect(content.pinned.map(\.isPinned) == [true, true])
        #expect(content.groups.map(\.folder) == ["/p/one", "/p/three"])
        #expect(content.groups[0].rows.map(\.id) == [.session("b")])
        #expect(content.row(.session("a"))?.isPinned == true)
        #expect(visible(content) == [.session("c"), .session("a"), .session("b"), .session("d")])
        #expect(visible(content, pinnedCollapsed: true) == [.session("b"), .session("d")])
    }

    @Test func archivedSessionsMoveToTheirFoldersArchivedList() {
        let content = SidebarContent(
            sessions: [
                session("a", "/p/one", "A", ago: 300),
                session("b", "/p/one", "B", ago: 60),
                session("c", "/p/two", "C", ago: 10),
                session("d", "/p/one", "D", ago: 900),
            ],
            terminals: [],
            settings: Tim3Settings(archivedSessions: ["a", "c", "d"])
        )

        #expect(content.groups.map(\.folder) == ["/p/one", "/p/two"])
        #expect(content.groups[0].rows.map(\.id) == [.session("b")])
        #expect(content.groups[0].archived.map(\.id) == [.session("a"), .session("d")])
        #expect(content.groups[1].rows.isEmpty)
        #expect(content.groups[1].archived.map(\.id) == [.session("c")])
        #expect(content.row(.session("a"))?.isArchived == true)
        #expect(content.row(.session("b"))?.isArchived == false)
        #expect(Set(content.allRows.filter(\.isArchived).map(\.id)) == [.session("a"), .session("c"), .session("d")])
        #expect(visible(content) == [.session("b")])
        #expect(visible(content, expanded: ["/p/one"]) == [.session("b"), .session("a"), .session("d")])
        #expect(visible(content, collapsed: ["/p/one"], expanded: ["/p/one", "/p/two"]) == [.session("c")])
    }

    @Test func aRunningArchivedSessionStaysVisible() {
        let terminal = LiveTerminal(id: UUID(), folder: "/p", sessionID: "a", createdAt: now)
        let content = SidebarContent(
            sessions: [session("a", "/p", "A", ago: 300)],
            terminals: [terminal],
            settings: Tim3Settings(archivedSessions: ["a"])
        )

        #expect(content.row(.session("a"))?.isRunning == true)
        #expect(content.row(.session("a"))?.isArchived == true)
        #expect(content.groups[0].rows.map(\.id) == [.session("a")])
        #expect(content.groups[0].archived.isEmpty)
    }

    @Test func pinWinsOverArchive() {
        let content = SidebarContent(
            sessions: [session("a", "/p", "A", ago: 300)],
            terminals: [],
            settings: Tim3Settings(pinnedSessions: ["a"], archivedSessions: ["a"])
        )

        #expect(content.pinned.map(\.id) == [.session("a")])
        #expect(content.row(.session("a"))?.isArchived == false)
    }

    @Test func aNewReplyInThePinnedSectionMarksIt() {
        let terminal = LiveTerminal(id: UUID(), folder: "/p", sessionID: "a", createdAt: now, hasNewReply: true)
        let content = SidebarContent(
            sessions: [session("a", "/p", "A", ago: 300), session("b", "/p", "B", ago: 30)],
            terminals: [terminal],
            settings: Tim3Settings(pinnedSessions: ["a"])
        )

        #expect(content.pinnedHasNewReply)
        #expect(content.groups.map(\.hasNewReply) == [false])
    }

    @Test func aNewReplyMarksTheRowOfItsTerminalAndItsGroup() {
        let bound = LiveTerminal(id: UUID(), folder: "/p/one", sessionID: "a", createdAt: now, hasNewReply: true)
        let fresh = LiveTerminal(id: UUID(), folder: "/p/two", sessionID: nil, createdAt: now, hasNewReply: true)
        let quiet = LiveTerminal(id: UUID(), folder: "/p/three", sessionID: "c", createdAt: now)
        let content = SidebarContent(
            sessions: [session("a", "/p/one", "A", ago: 10), session("b", "/p/one", "B", ago: 20), session("c", "/p/three", "C", ago: 30)],
            terminals: [bound, fresh, quiet],
            settings: Tim3Settings()
        )

        #expect(content.row(.session("a"))?.hasNewReply == true)
        #expect(content.row(.session("b"))?.hasNewReply == false)
        #expect(content.row(.terminal(fresh.id))?.hasNewReply == true)
        #expect(content.row(.session("c"))?.hasNewReply == false)
        #expect(content.groups.map(\.hasNewReply) == [true, true, false])
    }

    @Test func aWorkingTerminalMarksOnlyItsOwnRow() {
        let bound = LiveTerminal(id: UUID(), folder: "/p", sessionID: "a", createdAt: now, isWorking: true)
        let fresh = LiveTerminal(id: UUID(), folder: "/p", sessionID: nil, createdAt: now, isWorking: true)
        let quiet = LiveTerminal(id: UUID(), folder: "/p", sessionID: "b", createdAt: now)
        let content = SidebarContent(
            sessions: [session("a", "/p", "A", ago: 10), session("b", "/p", "B", ago: 20), session("c", "/p", "C", ago: 30)],
            terminals: [bound, fresh, quiet],
            settings: Tim3Settings()
        )

        #expect(content.row(.session("a"))?.isWorking == true)
        #expect(content.row(.terminal(fresh.id))?.isWorking == true)
        #expect(content.row(.session("b"))?.isWorking == false)
        #expect(content.row(.session("c"))?.isWorking == false)
    }
}

@Suite struct SessionSearchTests {
    private let now = Date()

    private var rows: [SidebarRow] {
        SidebarContent(
            sessions: [
                SessionSummary(id: "a", folder: "/code/alpha", title: "Fix login redirect loop", lastActivity: now.addingTimeInterval(-300), filePath: ""),
                SessionSummary(id: "b", folder: "/code/beta", title: "Write release notes", lastActivity: now.addingTimeInterval(-60), filePath: ""),
                SessionSummary(id: "c", folder: "/code/alpha", title: "Café menu", lastActivity: now.addingTimeInterval(-9000), filePath: ""),
            ],
            terminals: [],
            settings: Tim3Settings()
        ).allRows
    }

    @Test func emptyQueryListsEverySessionNewestFirst() {
        #expect(SessionSearch.results(rows, query: "  ").map(\.id) == [.session("b"), .session("a"), .session("c")])
    }

    @Test func everyTermMustMatchTheTitleOrFolderName() {
        #expect(SessionSearch.results(rows, query: "LOGIN").map(\.id) == [.session("a")])
        #expect(SessionSearch.results(rows, query: "alpha").map(\.id) == [.session("a"), .session("c")])
        #expect(SessionSearch.results(rows, query: "alpha loop").map(\.id) == [.session("a")])
        #expect(SessionSearch.results(rows, query: "beta loop").isEmpty)
    }

    @Test func ignoresAccents() {
        #expect(SessionSearch.results(rows, query: "cafe").map(\.id) == [.session("c")])
    }

    @Test func doesNotMatchTheFullFolderPath() {
        #expect(SessionSearch.results(rows, query: "code").isEmpty)
    }
}
