import AppKit
import SwiftUI
import Tim3Core

struct SessionFilesView: View {
    let model: AppModel

    var body: some View {
        let files = model.sessionFiles
        ZStack {
            if let session = files.session {
                if files.isEmpty {
                    Message(text: files.isLoaded ? "No files yet" : "Loading…")
                } else {
                    FileList(files: files, opener: model.opener, folder: session.folder, now: model.now)
                }
            } else {
                Message(text: model.selection == nil ? "No session selected" : "No session file yet")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session-files")
    }
}

private struct Message: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Palette.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct FileList: View {
    @Bindable var files: SessionFilesModel
    let opener: Opener
    let folder: String
    let now: Date

    var body: some View {
        List(selection: $files.selection) {
            if !files.activity.changed.isEmpty {
                Section("Changed") {
                    ForEach(files.activity.changed) { file in
                        FileRow(path: file.path, folder: folder, detail: changedDetail(file))
                    }
                }
            }
            if !files.activity.read.isEmpty {
                Section("Read") {
                    ForEach(files.activity.read) { file in
                        FileRow(path: file.path, folder: folder, detail: RelativeTime.short(file.lastTouched, now: now))
                    }
                }
            }
            if !files.otherUncommitted.isEmpty {
                Section("Other Changes") {
                    ForEach(files.otherUncommitted, id: \.self) { path in
                        FileRow(path: path, folder: folder, detail: "")
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .contextMenu(forSelectionType: String.self) { paths in
            FileMenu(opener: opener, urls: urls(paths))
        } primaryAction: { paths in
            opener.open(urls(paths))
        }
    }

    private func urls(_ paths: Set<String>) -> [URL] {
        paths.sorted().map { URL(fileURLWithPath: $0) }
    }

    private func changedDetail(_ file: FileActivity) -> String {
        let edits = file.edits == 1 ? "1 edit" : "\(file.edits) edits"
        return edits + " · " + RelativeTime.short(file.lastTouched, now: now)
    }
}

private struct FileRow: View {
    let path: String
    let folder: String
    let detail: String

    var body: some View {
        let shown = ProjectPath.relative(path, to: folder)
        let directory = (shown as NSString).deletingLastPathComponent
        HStack(spacing: 6) {
            Image(systemName: path.hasSuffix("/") ? "folder" : "doc")
                .foregroundStyle(Palette.textSecondary)
                .frame(width: 16)
            Text(ProjectPath.displayName(shown))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .layoutPriority(1)
            if !directory.isEmpty {
                Text(directory)
                    .foregroundStyle(Palette.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer(minLength: 6)
            Text(detail)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(Palette.textTertiary)
                .lineLimit(1)
        }
        .font(.system(size: 13))
        .tag(path)
        .help(ProjectPath.abbreviate(path))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(shown)
        .accessibilityValue(detail)
        .accessibilityIdentifier("file-\(shown)")
    }
}

private struct FileMenu: View {
    let opener: Opener
    let urls: [URL]

    var body: some View {
        if let first = urls.first {
            Button("Open") { opener.open(urls) }
            Menu("Open With") {
                ForEach(opener.apps(for: first), id: \.self) { app in
                    Button(Opener.name(of: app)) { opener.open(urls, with: app) }
                }
            }
            Divider()
            Button("Reveal in Finder") { opener.reveal(urls) }
            Button("Copy Path") { Clipboard.copy(urls.map(\.path).joined(separator: "\n")) }
        }
    }
}
