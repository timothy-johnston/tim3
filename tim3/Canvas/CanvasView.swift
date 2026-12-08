import AppKit
import SwiftUI
import Tim3Core

struct CanvasView: View {
    let model: AppModel

    var body: some View {
        let selected = model.selectedTerminal
        let background = model.terminalBackground
        ZStack {
            TerminalCanvas(
                terminals: model.terminals,
                visibleID: selected?.id,
                focusRequest: model.focusRequest,
                backgroundHex: background?.hex ?? ""
            )
            if selected == nil {
                PlaceholderView(model: model)
                    .environment(\.colorScheme, (background?.isDark ?? model.isDark) ? .dark : .light)
            }
        }
        .background(background.map { Color(nsColor: $0.nsColor) } ?? Palette.canvas)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    model.toggleLightDark()
                } label: {
                    Label(
                        model.isDark ? "Light Appearance" : "Dark Appearance",
                        systemImage: model.isDark ? "sun.max" : "moon"
                    )
                }
                .help(model.isDark ? "Switch to Light" : "Switch to Dark")
                .accessibilityIdentifier("appearance-button")
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    model.setShowsSessionFiles(!model.settings.showsSessionFiles)
                } label: {
                    Label("Session Files", systemImage: "sidebar.trailing")
                }
                .help(model.settings.showsSessionFiles ? "Hide Session Files" : "Show Session Files")
                .accessibilityIdentifier("session-files-button")
            }
        }
    }
}

struct TerminalCanvas: NSViewRepresentable {
    let terminals: [Terminal]
    let visibleID: UUID?
    let focusRequest: Int
    let backgroundHex: String

    final class Coordinator {
        var appliedFocusRequest = 0
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> CanvasContainerView {
        CanvasContainerView()
    }

    func updateNSView(_ container: CanvasContainerView, context: Context) {
        container.backgroundHex = backgroundHex
        let views = terminals.map(\.view)
        for subview in container.subviews where !views.contains(where: { $0 === subview }) {
            subview.removeFromSuperview()
        }
        for view in views where view.superview !== container {
            view.frame = container.bounds
            view.autoresizingMask = [.width, .height]
            container.addSubview(view)
        }
        var visibleView: TerminalSurfaceView?
        for terminal in terminals {
            let visible = terminal.id == visibleID
            terminal.view.setVisible(visible)
            if visible { visibleView = terminal.view }
        }
        guard focusRequest != context.coordinator.appliedFocusRequest else { return }
        context.coordinator.appliedFocusRequest = focusRequest
        guard let visibleView else { return }
        DispatchQueue.main.async {
            visibleView.window?.makeFirstResponder(visibleView)
        }
    }
}

final class CanvasContainerView: NSView {
    var backgroundHex = ""

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityIdentifier() -> String { "canvas" }
    override func accessibilityValue() -> Any? { backgroundHex }
}

struct PlaceholderView: View {
    let model: AppModel

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .padding(24)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var content: some View {
        VStack(spacing: 8) {
            Image(systemName: "terminal")
                .font(.system(size: 28))
                .foregroundStyle(Palette.textTertiary)
                .padding(.bottom, 4)
            if let row = model.selectedRow, let sessionID = row.sessionID {
                heading(row.title)
                body("Not running. Resume it in \(ProjectPath.displayName(row.folder)).")
                Button("Resume") { model.resume(sessionID) }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 8)
                    .accessibilityIdentifier("resume-button")
                if let session = model.selectedSession {
                    RecapView(session: session, now: model.now)
                        .padding(.top, 20)
                }
            } else {
                heading("No session selected")
                body("Pick a session in the sidebar, or start a new one.")
                Button("New Session") { model.startNewSession() }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 8)
                    .accessibilityIdentifier("placeholder-new-session-button")
                DefaultFolderView(model: model)
                    .padding(.top, 12)
            }
        }
        .frame(maxWidth: 480)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Palette.textPrimary)
            .multilineTextAlignment(.center)
            .lineLimit(3)
    }

    private func body(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Palette.textSecondary)
            .multilineTextAlignment(.center)
    }
}

struct RecapView: View {
    let session: SessionSummary
    let now: Date
    @State private var recap: SessionRecap?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let recap, !recap.isEmpty {
                if let text = recap.recap {
                    section("Recap", time: recap.recapAt, text: text, lines: 6, id: "recap-text")
                }
                if let text = recap.lastPrompt {
                    section("Last Prompt", time: nil, text: text, lines: 4, id: "last-prompt-text")
                }
                if let text = recap.lastReply {
                    section("Last Reply", time: nil, text: text, lines: 8, id: "last-reply-text")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: session) {
            let url = URL(fileURLWithPath: session.filePath)
            recap = await Task.detached { try? SessionRecapReader.read(url: url) }.value
        }
    }

    private func section(_ title: String, time: Date?, text: String, lines: Int, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                if let time {
                    Text(RelativeTime.short(time, now: now))
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.textTertiary)
                }
            }
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(lines)
                .textSelection(.enabled)
                .help(text)
                .accessibilityIdentifier(id)
        }
    }
}

struct DefaultFolderView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 4) {
            if let folder = model.defaultFolder {
                Text("New sessions start in \(ProjectPath.displayName(folder))")
                    .help(ProjectPath.abbreviate(folder))
                    .accessibilityIdentifier("default-folder-text")
                HStack(spacing: 12) {
                    Button("Change…") { model.chooseDefaultFolder() }
                        .accessibilityIdentifier("change-default-folder-button")
                    Button("Clear") { model.clearDefaultFolder() }
                        .accessibilityIdentifier("clear-default-folder-button")
                }
            } else {
                Text("New sessions ask for a folder.")
                    .accessibilityIdentifier("default-folder-text")
                Button("Set Default Folder…") { model.chooseDefaultFolder() }
                    .accessibilityIdentifier("set-default-folder-button")
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(Palette.textSecondary)
        .buttonStyle(.link)
    }
}
