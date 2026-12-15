import AppKit
import SwiftUI
import Tim3Core

@main
struct Tim3App: App {
    static let mainWindowID = "main"
    static let helpWindowID = "help"
    static let mainWindowSize = CGSize(width: 1200, height: 760)

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("tim3", id: Self.mainWindowID) {
            ContentView(model: delegate.model)
        }
        .windowToolbarStyle(.unifiedCompact)
        .defaultSize(Self.mainWindowSize)
        .commands {
            AppCommands(model: delegate.model, updater: delegate.updater)
        }
        Window("tim3 Help", id: Self.helpWindowID) {
            HelpView()
        }
        .defaultSize(width: 620, height: 720)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    let updater = Updater()
    private var windowObserver: NSObjectProtocol?
    private var testScreenObservers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start()
        keepTestWindowsOnMainScreen()
        windowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { notification in
            let closing = notification.object as? NSWindow
            MainActor.assumeIsolated {
                guard let closing, Self.isWindow(closing, id: Tim3App.mainWindowID) else { return }
                let helpWindows = NSApp.windows.filter { Self.isWindow($0, id: Tim3App.helpWindowID) }
                DispatchQueue.main.async {
                    helpWindows.forEach { $0.close() }
                }
            }
        }
    }

    private static func isWindow(_ window: NSWindow, id: String) -> Bool {
        window.identifier?.rawValue.hasPrefix(id) == true
    }

    private func keepTestWindowsOnMainScreen() {
        guard ProcessInfo.processInfo.environment["TIM3_TEST_MAIN_SCREEN"] == "1" else { return }
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didMoveNotification] {
            let observer = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { notification in
                let window = notification.object as? NSWindow
                MainActor.assumeIsolated {
                    guard let window else { return }
                    Self.moveToMainScreen(window)
                }
            }
            testScreenObservers.append(observer)
        }
    }

    private static func moveToMainScreen(_ window: NSWindow) {
        let isMain = isWindow(window, id: Tim3App.mainWindowID)
        guard isMain || isWindow(window, id: Tim3App.helpWindowID),
              !window.styleMask.contains(.fullScreen),
              let screen = NSScreen.screens.first,
              !screen.frame.contains(window.frame) else { return }
        let visible = screen.visibleFrame
        let wanted = isMain ? Tim3App.mainWindowSize : window.frame.size
        let size = NSSize(width: min(wanted.width, visible.width), height: min(wanted.height, visible.height))
        let origin = NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2)
        window.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.waitForSaves()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.hasRunningProcesses else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Quit tim3?"
        alert.informativeText = "A process is still running in a terminal. Quitting ends it."
        alert.addButton(withTitle: "Quit")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else {
            if !sender.windows.contains(where: { $0.isVisible }) {
                model.openMainWindow?(id: Tim3App.mainWindowID)
            }
            return .terminateCancel
        }
        return .terminateNow
    }
}

struct ContentView: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model)
                .navigationSplitViewColumnWidth(min: 200, ideal: 260, max: 420)
        } detail: {
            CanvasView(model: model)
                .inspector(isPresented: model.sessionFilesBinding) {
                    SessionFilesView(model: model)
                        .inspectorColumnWidth(min: 220, ideal: 300, max: 480)
                }
        }
        .overlay(alignment: .top) {
            if model.isSwitcherOpen {
                ZStack(alignment: .top) {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .onTapGesture { model.closeSwitcher() }
                    SwitcherView(model: model)
                        .padding(.top, 10)
                }
            }
        }
        .windowToolbarFullScreenVisibility(.onHover)
        .navigationTitle(model.windowTitle)
        .navigationSubtitle(model.windowSubtitle)
        .onAppear { model.openMainWindow = openWindow }
    }
}

struct AppCommands: Commands {
    let model: AppModel
    let updater: Updater
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            CheckForUpdatesButton(updater: updater)
        }
        CommandGroup(replacing: .help) {
            Button("tim3 Help") { openWindow(id: Tim3App.helpWindowID) }
                .keyboardShortcut("?")
            Button("Licenses") { model.openLicenses() }
        }
        CommandGroup(replacing: .newItem) {
            Button(model.defaultFolder == nil ? "New Session…" : "New Session") { model.startNewSession() }
                .keyboardShortcut("n")
            Button("New Session in Folder…") { model.chooseFolderForNewSession() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Divider()
            Button("Set Default Folder…") { model.chooseDefaultFolder() }
            Button("Clear Default Folder") { model.clearDefaultFolder() }
                .disabled(model.defaultFolder == nil)
            Divider()
            Button("Choose Claude Code Folder…") { model.chooseClaudeFolder() }
            Button("Use Default Claude Code Folder") { model.useDefaultClaudeFolder() }
                .disabled(model.settings.claudeFolder == nil)
        }
        CommandGroup(replacing: .saveItem) {
            Button("Stop Session") { model.stopSelectedSession() }
                .keyboardShortcut("w")
                .disabled(model.selectedTerminal == nil)
            Button("Close Window") { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut("w", modifiers: [.command, .shift])
        }
        CommandMenu("Go") {
            Button("Go to Session…") { model.openSwitcher() }
                .keyboardShortcut("p")
            let running = Array(model.runningRowIDs.prefix(9).enumerated())
            if !running.isEmpty {
                Divider()
            }
            ForEach(running, id: \.element) { index, id in
                Button(model.content.row(id)?.title ?? SidebarContent.newSessionTitle) { model.select(id) }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))))
            }
        }
        CommandGroup(before: .sidebar) {
            Picker("Appearance", selection: Binding(get: { model.settings.appearance }, set: { model.setAppearance($0) })) {
                Text("System").tag(Appearance.system)
                Text("Light").tag(Appearance.light)
                Text("Dark").tag(Appearance.dark)
            }
            Picker(
                "Terminal Theme",
                selection: Binding(get: { model.settings.terminalTheme }, set: { model.setTheme($0) })
            ) {
                Text(TerminalTheme.tim3.displayName).tag(TerminalTheme.tim3)
                Divider()
                ForEach(TerminalTheme.curated, id: \.self) { theme in
                    Text(theme.displayName).tag(theme)
                }
                Divider()
                Text(TerminalTheme.ghostty.displayName).tag(TerminalTheme.ghostty)
            }
            Toggle("Show Session Files", isOn: model.sessionFilesBinding)
                .keyboardShortcut("0", modifiers: [.command, .option])
            Divider()
        }
    }
}
