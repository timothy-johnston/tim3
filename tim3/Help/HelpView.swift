import SwiftUI

struct HelpTopic: Identifiable {
    let title: String
    let items: [String]
    var id: String { title }
}

struct HelpShortcut: Identifiable {
    let keys: String
    let action: String
    var id: String { action }
}

enum HelpContent {
    static let topics: [HelpTopic] = [
        HelpTopic(title: "Sessions", items: [
            "The sidebar lists your Claude Code sessions, grouped by project folder. The session with the newest message is first.",
            "Click a session to show it. A click never starts a session.",
            "A session that isn't running shows a recap: Claude Code's own recap (when recaps are on in Claude Code's `/config`), your last prompt, and Claude's last reply. Click **Resume**, or press Return in the sidebar, to run `claude --resume` in the session's folder.",
            "A running session's title is bright. A session that isn't running has a dimmed title. Terminals keep running when you show another session.",
            "**Stop Session** (⌘W) quits Claude Code and closes its terminal. The session stays in the list, and **Resume** picks it up again. A session's right-click menu has Resume or Stop Session.",
            "**Stop and Archive**, in a running session's right-click menu, stops the session and moves it to its folder's Archived list in one step.",
            "Stop Session asks first while Claude Code runs. **Don't ask again** turns the question off.",
            "To quit Claude Code but keep the terminal's shell, type `/exit` in the terminal.",
        ]),
        HelpTopic(title: "New Sessions", items: [
            "**New Session** (⌘N) runs `claude` in your default folder. With no default folder, it asks for a folder.",
            "**New Session in Folder…** (⇧⌘N) always asks for a folder.",
            "Set or clear the default folder in the File menu, or on the screen that shows when no session is selected.",
            "Right-click a folder for **New Session Here**, or click the + button next to the folder's name.",
        ]),
        HelpTopic(title: "New Replies", items: [
            "A small spinner shows next to a session's title while Claude works.",
            "A green dot and a bold title mark a session where Claude stopped since you last looked at it: it finished a reply, or it waits for you, for example at a permission prompt.",
            "A collapsed folder shows the dot when one of its sessions has a new reply.",
            "The dot clears when you show the session, or with **Mark as Read**.",
        ]),
        HelpTopic(title: "Organize", items: [
            "Point to a session, or select it while the sidebar has focus, to show its buttons: Mark as Read, Pin or Unpin, Archive or Unarchive, and Stop Session.",
            "**Rename…** is in a session's right-click menu. Return saves, and Escape cancels. The new name also shows in Claude Code's `/resume` list.",
            "Before version 0.2.0, names were kept only in tim3. **Reset Name** removes such a name.",
            "**Pin** moves a session to the Pinned section at the top. You can also drag a session onto Pinned. Drag it onto a folder to unpin it.",
            "**Archive** moves a session into its folder's dimmed **Archived** row, at the end of the folder. Click **Archived** to show or hide those sessions. Running sessions can't be archived.",
            "A folder's right-click menu has **Archive All Sessions** and **Unarchive All Sessions**.",
            "Right-click a session for **Copy Session ID**. Right-click a folder for **Reveal in Finder** and **Copy Path**.",
        ]),
        HelpTopic(title: "Select Many Sessions", items: [
            "⌘-click a session to add it to the selection, or to remove it. ⇧-click to select every session between the last session you clicked and this one. A plain click selects only that session.",
            "⌘-click and ⇧-click don't change the session on the right.",
            "Right-click a selected session to act on every selected session, for example **Archive 14 Sessions**. Its buttons act on all of them too. Each action takes only the sessions it applies to: running sessions are not archived, for example.",
            "Drag a selected session onto Pinned to pin every selected session, or onto a folder to unpin them.",
        ]),
        HelpTopic(title: "Move Around", items: [
            "**Go to Session…** (⌘P) finds sessions by title or folder name, archived ones too. Up and Down pick a result, Return shows it, and Escape closes the panel. Showing an archived session from here unarchives it.",
            "⌘1 to ⌘9 show your running terminals in the order you opened them. The Go menu lists them.",
            "Up and Down move through the sidebar when it has focus.",
            "In full screen, the toolbar hides so the terminal gets the whole height. Move the pointer to the top of the screen to show it with the menu bar.",
        ]),
        HelpTopic(title: "Session Files", items: [
            "**Show Session Files** (⌥⌘0, or the toolbar button) opens a pane with the files Claude changed and read in the selected session, plus other uncommitted changes in the folder.",
            "Double-click a file to open it. Scripts and apps show in Finder and never run. Right-click a file for **Open**, **Open With**, **Reveal in Finder**, and **Copy Path**.",
            "⌘-click a file path in the terminal to open the file, even with a line number such as `src/app.swift:42`. Web links open in your browser. Other links ask first.",
        ]),
        HelpTopic(title: "Appearance", items: [
            "The toolbar button switches between light and dark. View > **Appearance** also has System.",
            "View > **Terminal Theme** picks the terminal colors. **Use my Ghostty config** uses the colors from your Ghostty config.",
            "The terminal always reads your Ghostty config for its other settings.",
        ]),
        HelpTopic(title: "Quit and Relaunch", items: [
            "Closing the window quits tim3. Quitting ends the Claude processes in its terminals, so tim3 asks first when one is running.",
            "On the next launch, tim3 reopens those terminals with `claude --resume`, in the same order.",
        ]),
        HelpTopic(title: "Your Data", items: [
            "tim3 adds nothing to your Claude sessions. It reads Claude Code's files and writes to them only when you rename a session: it adds one line with the name, which Claude never sees.",
            "Your pins, archive, and settings are in `~/Library/Application Support/tim3/tim3.json`.",
            "tim3 runs git read-only, so it never changes your repositories.",
            "tim3 reads sessions from `~/.claude`. If Claude Code keeps them in another folder, choose it with **File > Choose Claude Code Folder…**. **Use Default Claude Code Folder** goes back. This changes only where tim3 reads, not where `claude` saves.",
        ]),
        HelpTopic(title: "Updates", items: [
            "tim3 checks for a new version every two hours. When one is out, it shows what's new and asks before it updates.",
            "**Check for Updates…** in the tim3 menu checks now.",
            "The check sends nothing about your sessions.",
        ]),
        HelpTopic(title: "License", items: [
            "tim3 is open source under the MIT License. Help > **Licenses** shows its license and the licenses of the code it includes.",
        ]),
    ]

    static let shortcuts: [HelpShortcut] = [
        HelpShortcut(keys: "⌘N", action: "New Session"),
        HelpShortcut(keys: "⇧⌘N", action: "New Session in Folder…"),
        HelpShortcut(keys: "⌘W", action: "Stop Session"),
        HelpShortcut(keys: "⇧⌘W", action: "Close Window (quits tim3)"),
        HelpShortcut(keys: "⌘P", action: "Go to Session…"),
        HelpShortcut(keys: "⌘1 – ⌘9", action: "Show a running terminal"),
        HelpShortcut(keys: "⌥⌘0", action: "Show Session Files"),
        HelpShortcut(keys: "Return", action: "Resume the selected session (sidebar)"),
        HelpShortcut(keys: "↑ ↓", action: "Move through the sidebar"),
        HelpShortcut(keys: "⌘-click", action: "Add a session to the selection, or remove it (sidebar)"),
        HelpShortcut(keys: "⇧-click", action: "Select a range of sessions (sidebar)"),
        HelpShortcut(keys: "⌘-click", action: "Open a path or link in the terminal"),
        HelpShortcut(keys: "⌘?", action: "tim3 Help"),
    ]
}

struct HelpView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("tim3 Help")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                ForEach(HelpContent.topics) { topic in
                    VStack(alignment: .leading, spacing: 8) {
                        heading(topic.title)
                        ForEach(topic.items, id: \.self) { item in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("•")
                                    .foregroundStyle(Palette.textTertiary)
                                Text(LocalizedStringKey(item))
                                    .foregroundStyle(Palette.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    heading("Keyboard Shortcuts")
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                        ForEach(HelpContent.shortcuts) { shortcut in
                            GridRow {
                                Text(shortcut.keys)
                                    .font(.system(size: 13, design: .monospaced))
                                    .foregroundStyle(Palette.textSecondary)
                                Text(shortcut.action)
                                    .foregroundStyle(Palette.textPrimary)
                            }
                        }
                    }
                }
            }
            .font(.system(size: 13))
            .textSelection(.enabled)
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.canvas)
        .accessibilityIdentifier("help")
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Palette.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }
}
