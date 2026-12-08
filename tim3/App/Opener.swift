import AppKit
import Tim3Core

struct Opener {
    let testLog: URL?

    func open(_ urls: [URL]) {
        var blocked: [URL] = []
        for url in urls {
            if SafeFile.canOpen(url) {
                launch(url)
            } else {
                blocked.append(url)
            }
        }
        if !blocked.isEmpty {
            reveal(blocked)
        }
    }

    func open(_ urls: [URL], with app: URL) {
        if record(urls.map { "open-with \(app.path) \($0.path)" }) { return }
        NSWorkspace.shared.open(urls, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    func reveal(_ urls: [URL]) {
        if record(urls.map { "reveal \($0.path)" }) { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    func launch(_ url: URL) {
        if record(["open \(url.isFileURL ? url.path : url.absoluteString)"]) { return }
        NSWorkspace.shared.open(url)
    }

    func apps(for url: URL) -> [URL] {
        NSWorkspace.shared.urlsForApplications(toOpen: url).sorted {
            Self.name(of: $0).localizedStandardCompare(Self.name(of: $1)) == .orderedAscending
        }
    }

    static func name(of app: URL) -> String {
        FileManager.default.displayName(atPath: app.path)
    }

    private func record(_ lines: [String]) -> Bool {
        guard let testLog else { return false }
        let text = lines.map { $0 + "\n" }.joined()
        if let handle = try? FileHandle(forWritingTo: testLog) {
            handle.seekToEndOfFile()
            handle.write(Data(text.utf8))
            try? handle.close()
        } else {
            try? Data(text.utf8).write(to: testLog)
        }
        return true
    }
}
