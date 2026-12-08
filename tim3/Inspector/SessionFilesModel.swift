import Foundation
import Tim3Core

@Observable
final class SessionFilesModel {
    private(set) var session: SessionSummary?
    private(set) var activity = SessionActivity()
    private(set) var uncommitted: [String] = []
    private(set) var isLoaded = false
    var selection = Set<String>()

    @ObservationIgnored private var readers: [String: SessionActivityReader] = [:]
    @ObservationIgnored private var running = false
    @ObservationIgnored private var pending = false
    @ObservationIgnored private var pendingGit = false

    var otherUncommitted: [String] {
        let changed = Set(activity.changed.map(\.path))
        return uncommitted.filter { !changed.contains($0) }
    }

    var isEmpty: Bool {
        activity.files.isEmpty && otherUncommitted.isEmpty
    }

    func show(_ session: SessionSummary?) {
        guard session?.id != self.session?.id || session?.filePath != self.session?.filePath else { return }
        self.session = session
        selection = []
        uncommitted = []
        activity = session.flatMap { readers[$0.id]?.activity } ?? SessionActivity()
        isLoaded = false
        refresh(git: true)
    }

    func select(_ path: String) {
        guard activity.files[path] != nil || uncommitted.contains(path) else { return }
        selection = [path]
    }

    func sessionFileDidChange() {
        refresh(git: false)
    }

    private func refresh(git: Bool) {
        guard let session else { return }
        pendingGit = pendingGit || git
        guard !running else {
            pending = true
            return
        }
        running = true
        let runGit = pendingGit
        pendingGit = false
        let reader = readers[session.id] ?? SessionActivityReader()
        Task {
            let result = await Task.detached {
                var reader = reader
                let sawResult = (try? reader.update(from: URL(fileURLWithPath: session.filePath))) ?? false
                let checksGit = runGit || sawResult
                return (reader, checksGit, checksGit ? GitStatus.changedFiles(in: session.folder) ?? [] : [])
            }.value
            readers[session.id] = result.0
            if self.session?.id == session.id {
                activity = result.0.activity
                if result.1 { uncommitted = result.2 }
                isLoaded = true
            }
            running = false
            if pending {
                pending = false
                refresh(git: false)
            }
        }
    }
}
