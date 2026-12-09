import Foundation
import Testing
@testable import Tim3Core

@Suite struct RowSelectionTests {
    private let order: [RowID] = ["a", "b", "c", "d", "e"].map { .session($0) }

    @Test func selectReplacesTheSelection() {
        var selection = RowSelection()
        selection.select(.session("a"))
        selection.toggle(.session("c"))
        selection.select(.session("b"))

        #expect(selection.ids == [.session("b")])
        #expect(!selection.isMultiple)

        selection.select(nil)
        #expect(selection.ids.isEmpty)
    }

    @Test func toggleAddsAndRemoves() {
        var selection = RowSelection()
        selection.select(.session("a"))
        selection.toggle(.session("c"))

        #expect(selection.ids == [.session("a"), .session("c")])
        #expect(selection.isMultiple)

        selection.toggle(.session("a"))
        #expect(selection.ids == [.session("c")])
    }

    @Test func extendSelectsTheRangeFromTheAnchorInEitherDirection() {
        var selection = RowSelection()
        selection.select(.session("b"))
        selection.extend(to: .session("d"), in: order)

        #expect(selection.ids == [.session("b"), .session("c"), .session("d")])

        selection.extend(to: .session("a"), in: order)
        #expect(selection.ids == [.session("a"), .session("b")])
    }

    @Test func extendKeepsRowsAddedBeforeTheAnchor() {
        var selection = RowSelection()
        selection.select(.session("a"))
        selection.toggle(.session("c"))
        selection.extend(to: .session("e"), in: order)

        #expect(selection.ids == [.session("a"), .session("c"), .session("d"), .session("e")])

        selection.extend(to: .session("d"), in: order)
        #expect(selection.ids == [.session("a"), .session("c"), .session("d")])
    }

    @Test func extendWithAHiddenAnchorAddsTheRow() {
        var selection = RowSelection()
        selection.select(.session("hidden"))
        selection.extend(to: .session("c"), in: order)

        #expect(selection.ids == [.session("hidden"), .session("c")])

        selection.extend(to: .session("e"), in: order)
        #expect(selection.ids == [.session("hidden"), .session("c"), .session("d"), .session("e")])
    }

    @Test func updateMapsAndDropsRows() {
        let terminal = UUID()
        var selection = RowSelection()
        selection.select(.terminal(terminal))
        selection.toggle(.session("gone"))
        selection.toggle(.session("a"))
        selection.update { id in
            switch id {
            case .terminal: .session("bound")
            case .session("gone"): nil
            case .session: id
            }
        }

        #expect(selection.ids == [.session("bound"), .session("a")])

        selection.extend(to: .session("c"), in: order)
        #expect(selection.ids == [.session("bound"), .session("a"), .session("b"), .session("c")])
    }
}

@Suite struct SessionBatchTests {
    private func row(
        _ id: RowID,
        running: Bool = false,
        reply: Bool = false,
        pinned: Bool = false,
        archived: Bool = false
    ) -> SidebarRow {
        SidebarRow(
            id: id,
            folder: "/p",
            title: "T",
            lastActivity: Date(),
            isRunning: running,
            isWorking: false,
            isRenamed: false,
            hasNewReply: reply,
            isPinned: pinned,
            isArchived: archived
        )
    }

    @Test func eachActionTakesOnlyTheRowsItAppliesTo() {
        let fresh = UUID()
        let batch = SessionBatch([
            row(.session("plain")),
            row(.session("pinned"), pinned: true),
            row(.session("archived"), archived: true),
            row(.session("running"), running: true, reply: true),
            row(.session("running-archived"), running: true, archived: true),
            row(.terminal(fresh), running: true),
        ])

        #expect(batch.unread == [.session("running")])
        #expect(batch.toPin == ["plain", "archived", "running", "running-archived"])
        #expect(batch.toUnpin == ["pinned"])
        #expect(batch.toArchive == ["plain", "pinned"])
        #expect(batch.toUnarchive == ["archived", "running-archived"])
        #expect(batch.running == [.session("running"), .session("running-archived"), .terminal(fresh)])
        #expect(batch.toStopAndArchive == ["running"])
    }
}
