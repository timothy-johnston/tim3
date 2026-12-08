import Foundation

public struct RowSelection: Equatable, Sendable {
    public private(set) var ids: Set<RowID> = []
    private var anchor: RowID?
    private var base: Set<RowID> = []

    public init() {}

    public var isMultiple: Bool {
        ids.count > 1
    }

    public mutating func select(_ id: RowID?) {
        ids = id.map { [$0] } ?? []
        anchor = id
        base = []
    }

    public mutating func toggle(_ id: RowID) {
        if ids.remove(id) == nil {
            ids.insert(id)
        }
        anchor = id
        base = ids.subtracting([id])
    }

    public mutating func extend(to id: RowID, in order: [RowID]) {
        guard let anchor, let start = order.firstIndex(of: anchor), let end = order.firstIndex(of: id) else {
            ids.insert(id)
            anchor = id
            base = ids.subtracting([id])
            return
        }
        ids = base.union(order[min(start, end)...max(start, end)])
    }

    public mutating func update(_ transform: (RowID) -> RowID?) {
        ids = Set(ids.compactMap(transform))
        base = Set(base.compactMap(transform))
        anchor = anchor.flatMap(transform)
    }
}

public struct SessionBatch: Sendable {
    public let rows: [SidebarRow]

    public init(_ rows: [SidebarRow]) {
        self.rows = rows
    }

    public var unread: [RowID] {
        rows.filter(\.hasNewReply).map(\.id)
    }

    public var toPin: [String] {
        rows.filter { !$0.isPinned }.compactMap(\.sessionID)
    }

    public var toUnpin: [String] {
        rows.filter(\.isPinned).compactMap(\.sessionID)
    }

    public var toArchive: [String] {
        rows.filter(\.canArchive).compactMap(\.sessionID)
    }

    public var toUnarchive: [String] {
        rows.filter(\.isArchived).compactMap(\.sessionID)
    }

    public var running: [RowID] {
        rows.filter(\.isRunning).map(\.id)
    }

    public var toStopAndArchive: [String] {
        rows.filter { $0.isRunning && !$0.isArchived }.compactMap(\.sessionID)
    }
}
