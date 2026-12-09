import Foundation

public enum RowID: Hashable, Sendable {
    case session(String)
    case terminal(UUID)
}

public struct LiveTerminal: Hashable, Sendable {
    public let id: UUID
    public let folder: String
    public let sessionID: String?
    public let createdAt: Date
    public let hasNewReply: Bool
    public let isWorking: Bool

    public init(id: UUID, folder: String, sessionID: String?, createdAt: Date, hasNewReply: Bool = false, isWorking: Bool = false) {
        self.id = id
        self.folder = folder
        self.sessionID = sessionID
        self.createdAt = createdAt
        self.hasNewReply = hasNewReply
        self.isWorking = isWorking
    }
}

public struct SidebarRow: Identifiable, Hashable, Sendable {
    public let id: RowID
    public let folder: String
    public let title: String
    public let lastActivity: Date
    public let isRunning: Bool
    public let isWorking: Bool
    public let isRenamed: Bool
    public let hasNewReply: Bool
    public let isPinned: Bool
    public let isArchived: Bool

    public var sessionID: String? {
        guard case .session(let sessionID) = id else { return nil }
        return sessionID
    }

    public var canArchive: Bool {
        sessionID != nil && !isRunning && !isArchived
    }
}

public struct SidebarGroup: Identifiable, Hashable, Sendable {
    public let folder: String
    public let rows: [SidebarRow]
    public let archived: [SidebarRow]

    public var id: String { folder }

    public var hasNewReply: Bool {
        rows.contains { $0.hasNewReply }
    }
}

public struct SidebarContent: Sendable {
    public static let newSessionTitle = "New session"

    public let pinned: [SidebarRow]
    public let groups: [SidebarGroup]
    public let allRows: [SidebarRow]
    private let terminalRows: [UUID: RowID]

    public init(sessions: [SessionSummary], terminals: [LiveTerminal], settings: Tim3Settings) {
        let listed = Set(sessions.map(\.id))
        var terminalRows: [UUID: RowID] = [:]
        var runningSessions = Set<String>()
        var replySessions = Set<String>()
        var workingSessions = Set<String>()
        var pinned: [SidebarRow] = []
        var rows: [String: [SidebarRow]] = [:]
        var archived: [String: [SidebarRow]] = [:]
        var allRows: [SidebarRow] = []

        for terminal in terminals {
            if let sessionID = terminal.sessionID, listed.contains(sessionID) {
                terminalRows[terminal.id] = .session(sessionID)
                runningSessions.insert(sessionID)
                if terminal.hasNewReply { replySessions.insert(sessionID) }
                if terminal.isWorking { workingSessions.insert(sessionID) }
            } else {
                terminalRows[terminal.id] = .terminal(terminal.id)
                let row = SidebarRow(
                    id: .terminal(terminal.id),
                    folder: terminal.folder,
                    title: Self.newSessionTitle,
                    lastActivity: terminal.createdAt,
                    isRunning: true,
                    isWorking: terminal.isWorking,
                    isRenamed: false,
                    hasNewReply: terminal.hasNewReply,
                    isPinned: false,
                    isArchived: false
                )
                rows[terminal.folder, default: []].append(row)
                allRows.append(row)
            }
        }

        for session in sessions {
            let name = settings.sessionNames[session.id]
            let isRunning = runningSessions.contains(session.id)
            let isPinned = settings.pinnedSessions.contains(session.id)
            let row = SidebarRow(
                id: .session(session.id),
                folder: session.folder,
                title: name ?? session.title,
                lastActivity: session.lastActivity,
                isRunning: isRunning,
                isWorking: workingSessions.contains(session.id),
                isRenamed: name != nil,
                hasNewReply: replySessions.contains(session.id),
                isPinned: isPinned,
                isArchived: !isPinned && settings.archivedSessions.contains(session.id)
            )
            allRows.append(row)
            if isPinned {
                pinned.append(row)
            } else if row.isArchived && !isRunning {
                archived[session.folder, default: []].append(row)
            } else {
                rows[session.folder, default: []].append(row)
            }
        }

        self.terminalRows = terminalRows
        self.pinned = pinned.sorted(by: Self.newestFirst)
        self.allRows = allRows
        groups = Set(rows.keys).union(archived.keys)
            .map { folder in
                SidebarGroup(
                    folder: folder,
                    rows: (rows[folder] ?? []).sorted(by: Self.newestFirst),
                    archived: (archived[folder] ?? []).sorted(by: Self.newestFirst)
                )
            }
            .sorted { lhs, rhs in
                let left = lhs.rows.first?.lastActivity ?? .distantPast
                let right = rhs.rows.first?.lastActivity ?? .distantPast
                return left != right ? left > right : lhs.folder < rhs.folder
            }
    }

    public static let empty = SidebarContent(sessions: [], terminals: [], settings: Tim3Settings())

    public var pinnedHasNewReply: Bool {
        pinned.contains { $0.hasNewReply }
    }

    public func rowID(forTerminal id: UUID) -> RowID? {
        terminalRows[id]
    }

    public func row(_ id: RowID) -> SidebarRow? {
        if let row = pinned.first(where: { $0.id == id }) { return row }
        for group in groups {
            if let row = group.rows.first(where: { $0.id == id }) { return row }
            if let row = group.archived.first(where: { $0.id == id }) { return row }
        }
        return nil
    }

    public func visibleRows(
        collapsedFolders: Set<String>,
        pinnedCollapsed: Bool,
        expandedArchives: Set<String>
    ) -> [SidebarRow] {
        var visible = pinnedCollapsed ? [] : pinned
        for group in groups where !collapsedFolders.contains(group.folder) {
            visible += group.rows
            if expandedArchives.contains(group.folder) {
                visible += group.archived
            }
        }
        return visible
    }

    private static func newestFirst(_ lhs: SidebarRow, _ rhs: SidebarRow) -> Bool {
        if lhs.lastActivity != rhs.lastActivity { return lhs.lastActivity > rhs.lastActivity }
        return String(describing: lhs.id) < String(describing: rhs.id)
    }
}
