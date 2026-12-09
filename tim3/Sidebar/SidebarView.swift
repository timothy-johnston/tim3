import AppKit
import SwiftUI
import Tim3Core

struct SidebarView: View {
    let model: AppModel
    @FocusState private var focused: Bool

    var body: some View {
        let content = model.content
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                PinnedHeader(model: model, hasNewReply: content.pinnedHasNewReply)
                if !model.isPinnedCollapsed {
                    if content.pinned.isEmpty {
                        PinDropZone(model: model)
                    }
                    ForEach(content.pinned, id: \.pinnedListID) { row in
                        SessionRow(model: model, row: row, sidebarFocused: focused)
                    }
                }
                ForEach(content.groups) { group in
                    ProjectHeader(model: model, group: group)
                        .padding(.top, Metrics.groupGap)
                    if !model.isCollapsed(group.folder) {
                        ForEach(group.rows) { row in
                            SessionRow(model: model, row: row, sidebarFocused: focused)
                        }
                        if !group.archived.isEmpty {
                            ArchivedHeader(model: model, group: group)
                            if model.isArchiveExpanded(group.folder) {
                                ForEach(group.archived, id: \.archivedListID) { row in
                                    SessionRow(model: model, row: row, sidebarFocused: focused)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 6)
            .animation(.spring(duration: 0.2), value: content.pinned)
            .animation(.spring(duration: 0.2), value: content.groups)
        }
        .overlay {
            if model.hasLoadedSessions && content.groups.isEmpty && content.pinned.isEmpty {
                VStack(spacing: 8) {
                    Text("No sessions yet")
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.textSecondary)
                    Text("tim3 reads sessions from \(ProjectPath.abbreviate(model.claudeConfigDirectory.path)).")
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.textTertiary)
                        .multilineTextAlignment(.center)
                    Button("Choose Claude Code Folder…") { model.chooseClaudeFolder() }
                        .controlSize(.small)
                }
                .padding(.horizontal, 16)
            }
        }
        .background(Palette.sidebar)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { handleKey { model.moveSelection(by: -1) } }
        .onKeyPress(.downArrow) { handleKey { model.moveSelection(by: 1) } }
        .onKeyPress(.return) { handleKey { model.openSelection() } }
        .accessibilityIdentifier("sidebar")
        .toolbar {
            ToolbarItem {
                Button {
                    model.startNewSession()
                } label: {
                    Label("New Session", systemImage: "square.and.pencil")
                }
                .help("New Session (⌘N)")
            }
        }
    }

    private func handleKey(_ action: () -> Void) -> KeyPress.Result {
        guard model.renamingSessionID == nil else { return .ignored }
        action()
        return .handled
    }
}

struct HeaderLabel: View {
    let name: String
    let collapsed: Bool
    let hasNewReply: Bool

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
                .rotationEffect(.degrees(collapsed ? 0 : 90))
                .animation(.easeOut(duration: 0.15), value: collapsed)
                .frame(width: Metrics.titleIndent)
            Text(name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
            if collapsed && hasNewReply {
                ReplyDot()
                    .padding(.leading, 6)
                    .accessibilityElement()
                    .accessibilityLabel("New reply")
                    .accessibilityIdentifier("new-reply-\(name)")
            }
        }
    }
}

struct PinnedHeader: View {
    let model: AppModel
    let hasNewReply: Bool
    @State private var targeted = false

    var body: some View {
        HStack(spacing: 0) {
            HeaderLabel(name: "Pinned", collapsed: model.isPinnedCollapsed, hasNewReply: hasNewReply)
            Spacer(minLength: 8)
        }
        .padding(.trailing, 4)
        .frame(height: Metrics.headerHeight)
        .background(DropHighlight(isOn: targeted))
        .contentShape(Rectangle())
        .padding(.horizontal, Metrics.sideInset)
        .onTapGesture { model.togglePinnedCollapsed() }
        .dropDestination(for: String.self) { ids, _ in
            model.dropSessions(ids, pinned: true)
        } isTargeted: { targeted = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pinned")
        .accessibilityIdentifier("pinned-header")
    }
}

struct PinDropZone: View {
    let model: AppModel
    @State private var targeted = false

    var body: some View {
        HStack(spacing: 0) {
            Text("Drag sessions here to pin them")
                .font(.system(size: 12))
                .foregroundStyle(Palette.textTertiary)
                .padding(.leading, Metrics.titleIndent)
            Spacer(minLength: 8)
        }
        .frame(height: Metrics.rowHeight)
        .background(DropHighlight(isOn: targeted))
        .contentShape(Rectangle())
        .padding(.horizontal, Metrics.sideInset)
        .dropDestination(for: String.self) { ids, _ in
            model.dropSessions(ids, pinned: true)
        } isTargeted: { targeted = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Drag sessions here to pin them")
        .accessibilityIdentifier("pin-drop-zone")
    }
}

struct DropHighlight: View {
    let isOn: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: Metrics.cornerRadius)
            .fill(isOn ? Palette.rowSelected : Color.clear)
    }
}

struct ProjectHeader: View {
    let model: AppModel
    let group: SidebarGroup
    @State private var hovering = false
    @State private var targeted = false

    var body: some View {
        let folder = group.folder
        let name = ProjectPath.displayName(folder)
        let canArchive = group.rows.contains(where: \.canArchive)
        let hasArchived = !group.archived.isEmpty || group.rows.contains(where: \.isArchived)
        HStack(spacing: 0) {
            HeaderLabel(name: name, collapsed: model.isCollapsed(folder), hasNewReply: group.hasNewReply)
            Spacer(minLength: 8)
            Button {
                model.newSession(in: folder)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.textSecondary)
            .opacity(hovering ? 1 : 0)
            .help("New Session in \(name)")
            .accessibilityLabel("New Session in \(name)")
            .accessibilityIdentifier("new-session-in-\(name)")
        }
        .padding(.trailing, 4)
        .frame(height: Metrics.headerHeight)
        .background(DropHighlight(isOn: targeted))
        .contentShape(Rectangle())
        .padding(.horizontal, Metrics.sideInset)
        .onHover { hovering = $0 }
        .onTapGesture { model.toggleCollapsed(folder) }
        .dropDestination(for: String.self) { ids, _ in
            model.dropSessions(ids, pinned: false)
        } isTargeted: { targeted = $0 }
        .help(ProjectPath.abbreviate(folder))
        .contextMenu {
            Button("New Session Here") { model.newSession(in: folder) }
            if canArchive || hasArchived {
                Divider()
            }
            if canArchive {
                Button("Archive All Sessions") { model.archiveSessions(inFolder: folder) }
            }
            if hasArchived {
                Button("Unarchive All Sessions") { model.unarchiveSessions(inFolder: folder) }
            }
            Divider()
            Button("Reveal in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder, isDirectory: true)])
            }
            Button("Copy Path") { Clipboard.copy(folder) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
        .accessibilityIdentifier("project-\(name)")
    }
}

struct SessionRow: View {
    let model: AppModel
    let row: SidebarRow
    let sidebarFocused: Bool
    @State private var hovering = false
    @State private var targeted = false

    var body: some View {
        let selected = model.isSelected(row.id)
        let renaming = row.sessionID != nil && model.renamingSessionID == row.sessionID
        let targets = model.targets(for: row)
        let batch = SessionBatch(targets)
        let actions = renaming ? [] : RowAction.actions(for: batch)
        let showsActions = !actions.isEmpty && (hovering || (model.selection == row.id && sidebarFocused))
        HStack(spacing: 0) {
            StatusDot(row: row)
                .frame(width: Metrics.titleIndent)
            if renaming, let sessionID = row.sessionID {
                RenameField(initial: row.title) { text in
                    model.commitRename(sessionID, to: text)
                } cancel: {
                    model.cancelRename()
                }
            } else {
                Text(row.title)
                    .font(.system(size: 13, weight: row.hasNewReply ? .semibold : (selected ? .medium : .regular)))
                    .foregroundStyle(row.isArchived ? Palette.textTertiary : Palette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 8)
            Text(RelativeTime.short(row.lastActivity, now: model.now))
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(Palette.textTertiary)
                .opacity(showsActions ? 0 : 1)
                .frame(minWidth: showsActions ? RowActions.width(actions.count) : 0, alignment: .trailing)
        }
        .padding(.trailing, 8)
        .frame(height: Metrics.rowHeight)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cornerRadius)
                .fill(selected || targeted ? Palette.rowSelected : (hovering ? Palette.rowHover : Color.clear))
        )
        .contentShape(Rectangle())
        .onTapGesture { model.click(row.id, modifiers: NSEvent.modifierFlags) }
        .accessibilityElement(children: renaming ? .contain : .ignore)
        .accessibilityLabel(row.title)
        .accessibilityValue(row.statusText)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(identifier)
        .accessibilityAction { model.select(row.id) }
        .overlay(alignment: .trailing) {
            if showsActions {
                RowActions(model: model, row: row, batch: batch, actions: actions)
                    .padding(.trailing, 4)
            }
        }
        .padding(.horizontal, Metrics.sideInset)
        .onHover { hovering = $0 }
        .help(row.isPinned ? ProjectPath.abbreviate(row.folder) : "")
        .contextMenu {
            if targets.count > 1 {
                BatchMenu(model: model, batch: batch)
            } else {
                menu
            }
        }
        .modifier(SessionDrag(sessionID: row.sessionID, count: batch.rows.compactMap(\.sessionID).count))
        .dropDestination(for: String.self) { ids, _ in
            model.dropSessions(ids, pinned: row.isPinned)
        } isTargeted: { targeted = $0 }
    }

    private var identifier: String {
        switch row.id {
        case .session(let sessionID): "session-\(sessionID)"
        case .terminal: "new-session-row"
        }
    }

    @ViewBuilder
    private var menu: some View {
        if let sessionID = row.sessionID, !row.isRunning {
            Button("Resume") { model.resume(sessionID) }
            Divider()
        }
        if row.hasNewReply {
            Button("Mark as Read") { model.perform(.markAsRead, on: [row]) }
            Divider()
        }
        if let sessionID = row.sessionID {
            Button("Rename…") { model.beginRename(sessionID) }
            if row.isRenamed {
                Button("Reset Name") { model.resetName(sessionID) }
            }
            Button("Copy Session ID") { Clipboard.copy(sessionID) }
            Divider()
            if row.isPinned {
                Button("Unpin") { model.perform(.unpin, on: [row]) }
            } else {
                Button("Pin") { model.perform(.pin, on: [row]) }
            }
            if row.isArchived {
                Button("Unarchive") { model.perform(.unarchive, on: [row]) }
            } else if row.canArchive {
                Button("Archive") { model.perform(.archive, on: [row]) }
            }
        }
        if row.isRunning {
            if row.sessionID != nil { Divider() }
            Button("Stop Session") { model.perform(.stopSession, on: [row]) }
            if row.sessionID != nil, !row.isArchived {
                Button("Stop and Archive") { model.perform(.stopAndArchive, on: [row]) }
            }
        }
    }
}

struct BatchMenu: View {
    let model: AppModel
    let batch: SessionBatch

    var body: some View {
        let actions = RowAction.actions(for: batch)
        if actions.contains(.markAsRead) {
            button(.markAsRead)
            Divider()
        }
        ForEach([RowAction.pin, .unpin, .archive, .unarchive].filter(actions.contains), id: \.self) { action in
            button(action)
        }
        if actions.contains(.stopSession) {
            Divider()
            button(.stopSession)
        }
        if !batch.toStopAndArchive.isEmpty {
            button(.stopAndArchive)
        }
    }

    private func button(_ action: RowAction) -> some View {
        Button(action.title(for: batch)) { model.perform(action, on: batch.rows) }
    }
}

enum RowAction: Hashable {
    case markAsRead
    case pin
    case unpin
    case archive
    case unarchive
    case stopSession
    case stopAndArchive

    static func actions(for batch: SessionBatch) -> [RowAction] {
        var actions: [RowAction] = []
        if !batch.unread.isEmpty { actions.append(.markAsRead) }
        if !batch.toPin.isEmpty { actions.append(.pin) }
        if !batch.toUnpin.isEmpty { actions.append(.unpin) }
        if !batch.toArchive.isEmpty { actions.append(.archive) }
        if !batch.toUnarchive.isEmpty { actions.append(.unarchive) }
        if !batch.running.isEmpty { actions.append(.stopSession) }
        return actions
    }

    var title: String {
        switch self {
        case .markAsRead: "Mark as Read"
        case .pin: "Pin"
        case .unpin: "Unpin"
        case .archive: "Archive"
        case .unarchive: "Unarchive"
        case .stopSession: "Stop Session"
        case .stopAndArchive: "Stop and Archive"
        }
    }

    func title(for batch: SessionBatch) -> String {
        guard batch.rows.count > 1 else { return title }
        switch self {
        case .markAsRead: return "Mark \(batch.unread.count) as Read"
        case .pin: return "Pin \(Self.sessions(batch.toPin.count))"
        case .unpin: return "Unpin \(Self.sessions(batch.toUnpin.count))"
        case .archive: return "Archive \(Self.sessions(batch.toArchive.count))"
        case .unarchive: return "Unarchive \(Self.sessions(batch.toUnarchive.count))"
        case .stopSession: return "Stop \(Self.sessions(batch.running.count))"
        case .stopAndArchive: return "Stop and Archive \(Self.sessions(batch.toStopAndArchive.count))"
        }
    }

    private static func sessions(_ count: Int) -> String {
        count == 1 ? "1 Session" : "\(count) Sessions"
    }

    var symbol: String {
        switch self {
        case .markAsRead: "checkmark.circle"
        case .pin: "pin"
        case .unpin: "pin.slash"
        case .archive: "archivebox"
        case .unarchive: "tray.and.arrow.up"
        case .stopSession: "stop.circle"
        case .stopAndArchive: "archivebox.circle"
        }
    }

    var name: String {
        switch self {
        case .markAsRead: "mark-as-read"
        case .pin: "pin"
        case .unpin: "unpin"
        case .archive: "archive"
        case .unarchive: "unarchive"
        case .stopSession: "stop-session"
        case .stopAndArchive: "stop-and-archive"
        }
    }
}

struct RowActions: View {
    static let buttonSize: CGFloat = 20

    static func width(_ count: Int) -> CGFloat {
        CGFloat(count) * buttonSize
    }

    let model: AppModel
    let row: SidebarRow
    let batch: SessionBatch
    let actions: [RowAction]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(actions, id: \.self) { action in
                Button {
                    model.perform(action, on: batch.rows)
                } label: {
                    Image(systemName: action.symbol)
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: Self.buttonSize, height: Self.buttonSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Palette.textSecondary)
                .help(action.title(for: batch))
                .accessibilityLabel(action.title(for: batch))
                .accessibilityIdentifier("\(action.name)-\(row.sessionID ?? "new-session")")
            }
        }
    }
}

struct SessionDrag: ViewModifier {
    let sessionID: String?
    let count: Int

    func body(content: Content) -> some View {
        if let sessionID, count > 1 {
            content
                .draggable(sessionID) {
                    Text("\(count) Sessions")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.textPrimary)
                        .padding(.horizontal, 10)
                        .frame(height: Metrics.rowHeight)
                        .background(RoundedRectangle(cornerRadius: Metrics.cornerRadius).fill(Palette.rowSelected))
                }
        } else if let sessionID {
            content
                .draggable(sessionID)
        } else {
            content
        }
    }
}

struct ArchivedHeader: View {
    let model: AppModel
    let group: SidebarGroup

    var body: some View {
        let expanded = model.isArchiveExpanded(group.folder)
        let title = "Archived (\(group.archived.count))"
        HStack(spacing: 0) {
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
                .rotationEffect(.degrees(expanded ? 90 : 0))
                .animation(.easeOut(duration: 0.15), value: expanded)
                .frame(width: Metrics.titleIndent)
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(Palette.textTertiary)
            Spacer(minLength: 8)
        }
        .frame(height: Metrics.rowHeight)
        .contentShape(Rectangle())
        .padding(.horizontal, Metrics.sideInset)
        .onTapGesture { model.toggleArchiveExpanded(group.folder) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("archived-\(ProjectPath.displayName(group.folder))")
        .accessibilityAction { model.toggleArchiveExpanded(group.folder) }
    }
}

struct RenameField: View {
    let initial: String
    let commit: (String) -> Void
    let cancel: () -> Void
    @State private var text = ""
    @State private var finished = false
    @FocusState private var focused: Bool

    var body: some View {
        TextField("Name", text: $text)
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(Palette.textPrimary)
            .focused($focused)
            .onSubmit { finish { commit(text) } }
            .onKeyPress(.escape) {
                finish(cancel)
                return .handled
            }
            .onChange(of: focused) { _, isFocused in
                if !isFocused { finish { commit(text) } }
            }
            .onAppear {
                text = initial
                DispatchQueue.main.async { focused = true }
            }
            .accessibilityIdentifier("rename-field")
    }

    private func finish(_ action: () -> Void) {
        guard !finished else { return }
        finished = true
        action()
    }
}

struct StatusDot: View {
    let row: SidebarRow

    var body: some View {
        ZStack {
            if row.isWorking {
                ProgressView()
                    .controlSize(.mini)
            } else if row.hasNewReply {
                ReplyDot()
            } else if row.isRunning {
                Circle()
                    .fill(Palette.running)
                    .frame(width: 6, height: 6)
            }
        }
    }
}

struct ReplyDot: View {
    var body: some View {
        Circle()
            .fill(Color.accentColor)
            .frame(width: 7, height: 7)
    }
}

extension SidebarRow {
    var pinnedListID: String {
        "pinned-\(id)"
    }

    var archivedListID: String {
        "archived-\(id)"
    }

    var statusText: String {
        if isWorking { return "Working" }
        if hasNewReply { return "New reply" }
        if isRunning { return "Running" }
        return isArchived ? "Archived" : "Not running"
    }
}

enum Clipboard {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
