import AppKit
import OSLog
import SwiftUI
import Tim3Core

@Observable
final class AppModel {
    nonisolated static let logger = Logger(subsystem: "io.github.timothy-johnston.tim3", category: "app")

    let paths: AppPaths
    private(set) var settings: Tim3Settings
    private(set) var content = SidebarContent.empty
    private(set) var terminals: [Terminal] = []
    private(set) var hasLoadedSessions = false
    private(set) var focusRequest = 0
    private(set) var now = Date()
    private(set) var isDark = false
    private(set) var terminalBackground: TerminalColor?
    private(set) var isSwitcherOpen = false
    var selection: RowID? {
        didSet {
            if oldValue != selection { rowSelection.select(selection) }
            clearVisibleReply()
            saveOpenTerminals()
            syncSessionFiles()
        }
    }
    private(set) var rowSelection = RowSelection()
    var renamingSessionID: String?
    let sessionFiles = SessionFilesModel()
    let opener: Opener
    @ObservationIgnored var openMainWindow: OpenWindowAction?

    @ObservationIgnored private var sessions: [String: SessionSummary] = [:]
    @ObservationIgnored private var pendingNames: [String: String] = [:]
    @ObservationIgnored private var sessionList: [SessionSummary] = []
    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private let saveQueue = DispatchQueue(label: "dev.tim3.settings")
    @ObservationIgnored private var index: SessionIndex
    @ObservationIgnored private let replies = ReplyTracker()
    @ObservationIgnored private var replySessions = Set<String>()
    @ObservationIgnored private var runtime: GhosttyRuntime?
    @ObservationIgnored private var watcher: DirectoryWatcher?
    @ObservationIgnored private var appearanceObservation: NSKeyValueObservation?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var clock: Timer?
    @ObservationIgnored private var refreshing = false
    @ObservationIgnored private var pendingRescan = true
    @ObservationIgnored private var pendingPaths = Set<String>()
    @ObservationIgnored private var started = false
    @ObservationIgnored private var restoredTerminals = false

    init(paths: AppPaths = .current()) {
        self.paths = paths
        opener = Opener(testLog: paths.testOpenLog)
        store = SettingsStore(supportDirectory: paths.supportDirectory)
        let settings = store.load()
        self.settings = settings
        index = SessionIndex(claudeConfigDirectory: Self.claudeConfigDirectory(settings: settings, paths: paths))
    }

    var claudeConfigDirectory: URL {
        Self.claudeConfigDirectory(settings: settings, paths: paths)
    }

    private static func claudeConfigDirectory(settings: Tim3Settings, paths: AppPaths) -> URL {
        settings.claudeFolder.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? paths.claudeConfigDirectory
    }

    func start() {
        guard !started else { return }
        started = true

        applyAppearance()
        isDark = Palette.isDark(NSApp.effectiveAppearance)
        runtime = GhosttyRuntime(planInputs: paths.ghosttyPlanInputs(theme: settings.terminalTheme), dark: isDark)
        terminalBackground = runtime?.background
        runtime?.onBackgroundChange = { [weak self] color in
            self?.terminalBackground = color
        }
        runtime?.onOpenURL = { [weak self] text, key in
            self?.openLink(text, surface: key)
        }

        appearanceObservation = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            Task { @MainActor in self?.appearanceDidChange() }
        }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.runtime?.setFocused(true)
                    self?.clearVisibleReply()
                }
            },
            center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.runtime?.setFocused(false) }
            },
        ]

        watchClaudeFolder()

        clock = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.now = Date() }
        }

        refreshSessions()
    }

    var selectedTerminal: Terminal? {
        guard let selection else { return nil }
        return terminals.first { content.rowID(forTerminal: $0.id) == selection }
    }

    var selectedRow: SidebarRow? {
        selection.flatMap { content.row($0) }
    }

    var selectedSession: SessionSummary? {
        selectedRow?.sessionID.flatMap { sessions[$0] }
    }

    var windowTitle: String {
        selectedRow?.title ?? "tim3"
    }

    var windowSubtitle: String {
        selectedRow.map { ProjectPath.abbreviate($0.folder) } ?? ""
    }

    var runningRowIDs: [RowID] {
        terminals.compactMap { content.rowID(forTerminal: $0.id) }
    }

    var hasRunningProcesses: Bool {
        terminals.contains { $0.view.hasRunningProcess }
    }

    func isCollapsed(_ folder: String) -> Bool {
        settings.collapsedFolders.contains(folder)
    }

    var isPinnedCollapsed: Bool {
        settings.pinnedCollapsed
    }

    func isArchiveExpanded(_ folder: String) -> Bool {
        settings.expandedArchives.contains(folder)
    }

    func isSelected(_ id: RowID) -> Bool {
        rowSelection.ids.contains(id)
    }

    private var visibleRows: [SidebarRow] {
        content.visibleRows(
            collapsedFolders: settings.collapsedFolders,
            pinnedCollapsed: settings.pinnedCollapsed,
            expandedArchives: settings.expandedArchives
        )
    }

    private var selectedRows: [SidebarRow] {
        visibleRows.filter { rowSelection.ids.contains($0.id) }
    }

    func targets(for row: SidebarRow) -> [SidebarRow] {
        guard rowSelection.isMultiple, rowSelection.ids.contains(row.id) else { return [row] }
        return selectedRows
    }

    func select(_ id: RowID) {
        selection = id
        rowSelection.select(id)
        renamingSessionID = nil
        focusRequest += 1
    }

    func click(_ id: RowID, modifiers: NSEvent.ModifierFlags) {
        let adds = modifiers.contains(.command)
        let extends = modifiers.contains(.shift)
        guard adds || extends, !rowSelection.ids.isEmpty else {
            select(id)
            return
        }
        renamingSessionID = nil
        if adds {
            rowSelection.toggle(id)
        } else {
            rowSelection.extend(to: id, in: visibleRows.map(\.id))
        }
    }

    func resume(_ sessionID: String) {
        unarchive([sessionID])
        let id = RowID.session(sessionID)
        selection = id
        renamingSessionID = nil
        if selectedTerminal == nil, let session = sessions[sessionID],
           let input = ClaudeCommand.resume(sessionID: sessionID),
           startTerminal(folder: session.folder, input: input, sessionID: sessionID) != nil {
            reveal(id)
        }
        focusRequest += 1
    }

    func openSelection() {
        guard let selection else { return }
        if case .session(let sessionID) = selection {
            resume(sessionID)
        } else {
            select(selection)
        }
    }

    func openSwitcher() {
        renamingSessionID = nil
        isSwitcherOpen = true
    }

    func closeSwitcher() {
        guard isSwitcherOpen else { return }
        isSwitcherOpen = false
        focusRequest += 1
    }

    func openFromSwitcher(_ id: RowID) {
        isSwitcherOpen = false
        if case .session(let sessionID) = id {
            unarchive([sessionID])
            reveal(id)
        }
        select(id)
    }

    func showRunning(at index: Int) {
        let ids = runningRowIDs
        guard ids.indices.contains(index) else { return }
        select(ids[index])
    }

    func moveSelection(by offset: Int) {
        let ids = visibleRows.map(\.id)
        guard !ids.isEmpty else { return }
        guard let selection, let index = ids.firstIndex(of: selection) else {
            self.selection = offset > 0 ? ids.first : ids.last
            return
        }
        self.selection = ids[min(max(index + offset, 0), ids.count - 1)]
    }

    var defaultFolder: String? {
        settings.defaultFolder
    }

    func startNewSession() {
        if let folder = settings.defaultFolder, FileManager.default.fileExists(atPath: folder) {
            newSession(in: folder)
        } else {
            chooseFolderForNewSession()
        }
    }

    func newSession(in folder: String) {
        guard let terminal = startTerminal(folder: folder, input: ClaudeCommand.newSession(), sessionID: nil) else {
            return
        }
        let id = content.rowID(forTerminal: terminal.id)
        selection = id
        renamingSessionID = nil
        focusRequest += 1
        settings.lastFolder = folder
        save()
        if let id { reveal(id) }
    }

    func chooseFolderForNewSession() {
        chooseFolder(prompt: "Start Session", message: "Choose a folder for the new Claude Code session.") {
            [weak self] folder in
            self?.newSession(in: folder)
        }
    }

    func chooseDefaultFolder() {
        chooseFolder(prompt: "Set Default", message: "Choose the folder where new sessions start.") {
            [weak self] folder in
            self?.setDefaultFolder(folder)
        }
    }

    func chooseClaudeFolder() {
        chooseFolder(
            prompt: "Choose",
            message: "Choose the folder where Claude Code keeps its sessions. It holds a projects folder.",
            start: claudeConfigDirectory.deletingLastPathComponent().path,
            showsHiddenFiles: true
        ) { [weak self] folder in
            self?.setClaudeFolder(folder)
        }
    }

    func useDefaultClaudeFolder() {
        setClaudeFolder(nil)
    }

    private func setClaudeFolder(_ folder: String?) {
        let chosen = folder == paths.claudeConfigDirectory.path ? nil : folder
        guard settings.claudeFolder != chosen else { return }
        settings.claudeFolder = chosen
        save()
        index = SessionIndex(claudeConfigDirectory: claudeConfigDirectory)
        watchClaudeFolder()
        pendingRescan = true
        refreshSessions()
    }

    private func watchClaudeFolder() {
        watcher?.stop()
        let watcher = DirectoryWatcher(root: claudeConfigDirectory, subdirectories: ["projects", "sessions"]) {
            [weak self] change in
            Task { @MainActor in self?.claudeFilesDidChange(change) }
        }
        watcher.start()
        self.watcher = watcher
    }

    func clearDefaultFolder() {
        setDefaultFolder(nil)
    }

    private func setDefaultFolder(_ folder: String?) {
        guard settings.defaultFolder != folder else { return }
        settings.defaultFolder = folder
        save()
    }

    private func chooseFolder(
        prompt: String,
        message: String,
        start: String? = nil,
        showsHiddenFiles: Bool = false,
        completion: @escaping (String) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = showsHiddenFiles
        panel.prompt = prompt
        panel.message = message
        if let start = start ?? settings.defaultFolder ?? settings.lastFolder {
            panel.directoryURL = URL(fileURLWithPath: start, isDirectory: true)
        }
        let handler: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else { return }
            completion(url.path)
        }
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            panel.beginSheetModal(for: window, completionHandler: handler)
        } else {
            panel.begin(completionHandler: handler)
        }
    }

    @discardableResult
    private func startTerminal(folder: String, input: String, sessionID: String?) -> Terminal? {
        guard let runtime,
              let view = TerminalSurfaceView(
                  runtime: runtime,
                  options: SurfaceOptions(workingDirectory: folder, initialInput: input)
              )
        else {
            Self.logger.error("could not start a terminal")
            showStartFailure()
            return nil
        }
        let terminal = Terminal(folder: folder, sessionID: sessionID, view: view)
        view.onClose = { [weak self, weak terminal] _ in
            guard let self, let terminal else { return }
            self.remove(terminal)
        }
        view.onBusyChange = { [weak self, weak terminal] busy in
            guard let self, let terminal else { return }
            self.workDidChange(terminal, working: busy)
        }
        terminals.append(terminal)
        rebuild()
        return terminal
    }

    func openLicenses() {
        opener.launch(paths.resourcesDirectory.appendingPathComponent("Licenses.txt"))
    }

    private func openLink(_ text: String, surface key: UInt?) {
        let folder = terminals.first { $0.view.key == key }?.folder ?? NSHomeDirectory()
        switch TerminalLink.resolve(text, folder: folder) {
        case .web(let url):
            opener.launch(url)
        case .file(let url):
            opener.open([url])
            sessionFiles.select(url.path)
        case .confirm(let url):
            confirmOpen(url)
        case .none:
            NSSound.beep()
        }
    }

    private func confirmOpen(_ url: URL) {
        guard let app = NSWorkspace.shared.urlForApplication(toOpen: url) else {
            NSSound.beep()
            return
        }
        let alert = NSAlert()
        alert.messageText = "Open this link in \(Opener.name(of: app))?"
        alert.informativeText = url.absoluteString
        alert.addButton(withTitle: "Open")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        opener.launch(url)
    }

    private func reveal(_ id: RowID) {
        guard let row = content.row(id) else { return }
        if row.isPinned {
            guard settings.pinnedCollapsed else { return }
            settings.pinnedCollapsed = false
        } else {
            guard settings.collapsedFolders.remove(row.folder) != nil else { return }
        }
        save()
    }

    private func restoreTerminals() {
        var shown: Terminal?
        for launch in TerminalRestore.launches(settings.openTerminals, sessions: sessions) {
            guard let terminal = startTerminal(folder: launch.folder, input: launch.input, sessionID: launch.sessionID)
            else { break }
            if launch.isSelected { shown = terminal }
        }
        restoredTerminals = true
        if selection == nil, let shown {
            selection = content.rowID(forTerminal: shown.id)
            focusRequest += 1
        }
        saveOpenTerminals()
    }

    private func saveOpenTerminals() {
        guard restoredTerminals else { return }
        let shown = selectedTerminal
        let open = terminals.map { OpenTerminal(folder: $0.folder, sessionID: $0.sessionID, isSelected: $0 === shown) }
        guard settings.openTerminals != open else { return }
        settings.openTerminals = open
        save()
    }

    private func markNewReply(_ terminal: Terminal) {
        guard !terminal.hasNewReply, !isInView(terminal) else { return }
        terminal.hasNewReply = true
        rebuild()
    }

    private func workDidChange(_ terminal: Terminal, working: Bool) {
        terminal.isWorking = working
        if !working, !isInView(terminal) {
            terminal.hasNewReply = true
        }
        rebuild()
    }

    private func isInView(_ terminal: Terminal) -> Bool {
        NSApp.isActive && selectedTerminal === terminal && terminal.view.window?.isVisible == true
    }

    private func clearVisibleReply() {
        guard NSApp.isActive, let terminal = selectedTerminal, terminal.hasNewReply else { return }
        terminal.hasNewReply = false
        rebuild()
    }

    func markAsRead(_ ids: [RowID]) {
        var changed = false
        for terminal in terminals where terminal.hasNewReply {
            guard let id = content.rowID(forTerminal: terminal.id), ids.contains(id) else { continue }
            terminal.hasNewReply = false
            changed = true
        }
        if changed { rebuild() }
    }

    private func watchReplies() {
        let sessionIDs = Set(terminals.compactMap(\.sessionID))
        guard sessionIDs != replySessions else { return }
        replySessions = sessionIDs
        let knownFiles = sessions.filter { sessionIDs.contains($0.key) }.mapValues(\.filePath)
        let replies = replies
        Task { await replies.watch(sessionIDs, knownFiles: knownFiles) }
    }

    private func checkReplies(_ change: DirectoryWatcher.Change) {
        guard !replySessions.isEmpty else { return }
        let paths = change.needsRescan ? replySessions.compactMap { sessions[$0]?.filePath } : change.paths
        guard !paths.isEmpty else { return }
        let replies = replies
        Task {
            let replied = await replies.sessionsWithNewReplies(in: paths)
            for terminal in terminals where terminal.sessionID.map(replied.contains) == true {
                markNewReply(terminal)
            }
        }
    }

    private func showStartFailure() {
        let alert = NSAlert()
        alert.messageText = "tim3 could not open a terminal."
        alert.informativeText = "The terminal engine did not start. Check Console for messages from io.github.timothy-johnston.tim3."
        alert.runModal()
    }

    func stopSelectedSession() {
        guard let selection else { return }
        stopSessions([selection])
    }

    func stopSessions(_ ids: [RowID], archiving: Bool = false) {
        let targets = terminals.filter { content.rowID(forTerminal: $0.id).map(ids.contains) == true }
        guard !targets.isEmpty else { return }
        guard settings.asksBeforeStopping, targets.contains(where: \.view.hasRunningProcess) else {
            stop(targets, archiving: archiving)
            return
        }
        let alert = NSAlert()
        switch (targets.count, archiving) {
        case (1, false):
            alert.messageText = "Stop this session?"
            alert.informativeText = "Claude Code quits and its terminal closes. The session stays in the list, and Resume picks it up again."
            alert.addButton(withTitle: "Stop Session")
        case (_, false):
            alert.messageText = "Stop \(targets.count) sessions?"
            alert.informativeText = "Claude Code quits and the terminals close. The sessions stay in the list, and Resume picks each one up again."
            alert.addButton(withTitle: "Stop Sessions")
        case (1, true):
            alert.messageText = "Stop and archive this session?"
            alert.informativeText = "Claude Code quits and its terminal closes. The session moves to its folder's Archived list."
            alert.addButton(withTitle: "Stop and Archive")
        case (_, true):
            alert.messageText = "Stop and archive \(targets.count) sessions?"
            alert.informativeText = "Claude Code quits and the terminals close. The sessions move to their folders' Archived lists."
            alert.addButton(withTitle: "Stop and Archive")
        }
        alert.addButton(withTitle: "Cancel")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't ask again"
        guard let window = targets[0].view.window ?? NSApp.keyWindow else {
            finishStopping(targets, archiving: archiving, response: alert.runModal(), suppress: alert.suppressionButton?.state == .on)
            return
        }
        alert.beginSheetModal(for: window) { [weak self] response in
            self?.finishStopping(targets, archiving: archiving, response: response, suppress: alert.suppressionButton?.state == .on)
        }
    }

    private func finishStopping(_ targets: [Terminal], archiving: Bool, response: NSApplication.ModalResponse, suppress: Bool) {
        guard response == .alertFirstButtonReturn else { return }
        if suppress {
            settings.asksBeforeStopping = false
            save()
        }
        stop(targets, archiving: archiving)
    }

    private func stop(_ targets: [Terminal], archiving: Bool) {
        let sessionIDs = targets.compactMap(\.sessionID)
        targets.forEach(remove)
        if archiving {
            archive(sessionIDs)
        }
    }

    private func remove(_ terminal: Terminal) {
        guard terminals.contains(where: { $0 === terminal }) else { return }
        terminal.view.close()
        terminal.view.removeFromSuperview()
        terminals.removeAll { $0 === terminal }
        rebuild()
    }

    func beginRename(_ sessionID: String) {
        renamingSessionID = sessionID
    }

    func cancelRename() {
        renamingSessionID = nil
    }

    func commitRename(_ sessionID: String, to text: String) {
        renamingSessionID = nil
        guard let name = TitleText.clean(text) else {
            resetName(sessionID)
            return
        }
        guard let session = sessions[sessionID],
              name != pendingNames[sessionID] ?? settings.sessionNames[sessionID] ?? session.title else { return }
        pendingNames[sessionID] = name
        rebuild()
        let path = session.filePath
        Task {
            do {
                try await Task.detached {
                    try SessionTitleWriter.append(title: name, sessionID: sessionID, toFileAt: path)
                }.value
                if settings.sessionNames.removeValue(forKey: sessionID) != nil {
                    save()
                }
            } catch {
                pendingNames[sessionID] = nil
                showRenameFailure(error)
            }
            rebuild()
        }
    }

    private func showRenameFailure(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "tim3 could not rename the session."
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }

    func resetName(_ sessionID: String) {
        guard settings.sessionNames.removeValue(forKey: sessionID) != nil else { return }
        save()
        rebuild()
    }

    func toggleCollapsed(_ folder: String) {
        if settings.collapsedFolders.remove(folder) == nil {
            settings.collapsedFolders.insert(folder)
        }
        save()
    }

    func togglePinnedCollapsed() {
        settings.pinnedCollapsed.toggle()
        save()
    }

    func toggleArchiveExpanded(_ folder: String) {
        if settings.expandedArchives.remove(folder) == nil {
            settings.expandedArchives.insert(folder)
        }
        save()
    }

    func perform(_ action: RowAction, on rows: [SidebarRow]) {
        let batch = SessionBatch(rows)
        switch action {
        case .markAsRead: markAsRead(batch.unread)
        case .pin: pin(batch.toPin)
        case .unpin: unpin(batch.toUnpin)
        case .archive: archive(batch.toArchive)
        case .unarchive: unarchive(batch.toUnarchive)
        case .stopSession: stopSessions(batch.running)
        case .stopAndArchive: stopSessions(batch.toStopAndArchive.map(RowID.session), archiving: true)
        }
        rowSelection.select(selection)
    }

    func pin(_ sessionIDs: [String]) {
        guard !sessionIDs.isEmpty else { return }
        settings.archivedSessions.subtract(sessionIDs)
        settings.pinnedSessions.formUnion(sessionIDs)
        save()
        rebuild()
    }

    func unpin(_ sessionIDs: [String]) {
        let pinned = settings.pinnedSessions.intersection(sessionIDs)
        guard !pinned.isEmpty else { return }
        settings.pinnedSessions.subtract(pinned)
        save()
        rebuild()
    }

    func dropSessions(_ sessionIDs: [String], pinned: Bool) -> Bool {
        var known = sessionIDs.filter { sessions[$0] != nil }
        guard !known.isEmpty else { return false }
        if rowSelection.isMultiple, known.contains(where: { rowSelection.ids.contains(.session($0)) }) {
            known = selectedRows.compactMap(\.sessionID)
        }
        if pinned {
            pin(known)
        } else {
            unpin(known)
        }
        rowSelection.select(selection)
        return true
    }

    func archive(_ sessionIDs: [String]) {
        let ids = sessionIDs.filter { content.row(.session($0))?.canArchive == true }
        guard !ids.isEmpty else { return }
        settings.pinnedSessions.subtract(ids)
        settings.archivedSessions.formUnion(ids)
        if case .session(let sessionID) = selection, ids.contains(sessionID) {
            selection = nil
        }
        save()
        rebuild()
    }

    func archiveSessions(inFolder folder: String) {
        let rows = content.groups.first { $0.folder == folder }?.rows ?? []
        archive(rows.compactMap(\.sessionID))
    }

    func unarchive(_ sessionIDs: [String]) {
        let archived = settings.archivedSessions.intersection(sessionIDs)
        guard !archived.isEmpty else { return }
        settings.archivedSessions.subtract(archived)
        save()
        rebuild()
    }

    func unarchiveSessions(inFolder folder: String) {
        guard let group = content.groups.first(where: { $0.folder == folder }) else { return }
        unarchive((group.rows + group.archived).compactMap(\.sessionID))
    }

    var sessionFilesBinding: Binding<Bool> {
        Binding(get: { self.settings.showsSessionFiles }, set: { self.setShowsSessionFiles($0) })
    }

    func setShowsSessionFiles(_ shows: Bool) {
        guard settings.showsSessionFiles != shows else { return }
        settings.showsSessionFiles = shows
        save()
        syncSessionFiles()
    }

    private func syncSessionFiles() {
        sessionFiles.show(settings.showsSessionFiles ? selectedSession : nil)
    }

    func setAppearance(_ appearance: Appearance) {
        settings.appearance = appearance
        save()
        applyAppearance()
        appearanceDidChange()
    }

    func toggleLightDark() {
        setAppearance(isDark ? .light : .dark)
    }

    func setTheme(_ theme: TerminalTheme) {
        guard settings.terminalTheme != theme else { return }
        settings.terminalTheme = theme
        save()
        runtime?.setTheme(theme)
    }

    private func applyAppearance() {
        NSApp.appearance = switch settings.appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    private func appearanceDidChange() {
        let dark = Palette.isDark(NSApp.effectiveAppearance)
        guard dark != isDark else { return }
        isDark = dark
        runtime?.setDark(dark)
    }

    private func claudeFilesDidChange(_ change: DirectoryWatcher.Change) {
        if change.needsRescan {
            pendingRescan = true
        } else {
            pendingPaths.formUnion(change.paths)
        }
        refreshSessions()
        refreshBindings()
        checkReplies(change)
        if settings.showsSessionFiles {
            sessionFiles.sessionFileDidChange()
        }
    }

    private func refreshSessions() {
        guard !refreshing else { return }
        refreshing = true
        Task {
            while pendingRescan || !pendingPaths.isEmpty {
                let rescan = pendingRescan
                let changed = Array(pendingPaths)
                pendingRescan = false
                pendingPaths = []
                let list = rescan ? await index.refresh() : await index.update(paths: changed)
                if let list { apply(list) }
            }
            refreshing = false
        }
    }

    private func apply(_ list: [SessionSummary]) {
        sessionList = list
        sessions = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        pendingNames = pendingNames.filter { sessions[$0.key]?.title != $0.value }
        hasLoadedSessions = true
        rebuild()
        if !restoredTerminals { restoreTerminals() }
    }

    private func refreshBindings() {
        let candidates = terminals.compactMap { terminal in
            terminal.view.foregroundProcessID.map { (terminal.id, $0) }
        }
        guard !candidates.isEmpty else { return }
        let directory = claudeConfigDirectory
        Task {
            let found = await Task.detached {
                candidates.compactMap { id, pid in
                    ClaudeProcessRecord.load(pid: pid, claudeConfigDirectory: directory).map { (id, $0.sessionId) }
                }
            }.value
            applyBindings(found)
        }
    }

    private func applyBindings(_ found: [(UUID, String)]) {
        var followed: UUID?
        var changed = false
        for (id, sessionID) in found {
            guard let terminal = terminals.first(where: { $0.id == id }), terminal.sessionID != sessionID else {
                continue
            }
            if selection != nil, selection == content.rowID(forTerminal: id) { followed = id }
            terminal.sessionID = sessionID
            changed = true
        }
        guard changed else { return }
        rebuild()
        if let followed { selection = content.rowID(forTerminal: followed) }
    }

    private func rebuild() {
        var shown = settings
        shown.sessionNames.merge(pendingNames) { $1 }
        content = SidebarContent(sessions: sessionList, terminals: terminals.map(\.live), settings: shown)
        rowSelection.update { id in
            switch id {
            case .terminal(let terminalID): content.rowID(forTerminal: terminalID)
            case .session: content.row(id) == nil ? nil : id
            }
        }
        switch selection {
        case .terminal(let id):
            selection = content.rowID(forTerminal: id)
        case .session(let sessionID) where sessions[sessionID] == nil:
            selection = terminals.first { $0.sessionID == sessionID }.flatMap { content.rowID(forTerminal: $0.id) }
        default:
            break
        }
        if let selection, content.row(selection) == nil {
            self.selection = nil
        }
        if let renamingSessionID, content.row(.session(renamingSessionID)) == nil {
            self.renamingSessionID = nil
        }
        saveOpenTerminals()
        syncSessionFiles()
        watchReplies()
    }

    func waitForSaves() {
        saveQueue.sync {}
    }

    private func save() {
        let snapshot = settings
        let store = store
        saveQueue.async {
            do {
                try store.save(snapshot)
            } catch {
                Self.logger.error("could not save settings: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
