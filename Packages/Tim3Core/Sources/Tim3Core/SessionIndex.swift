import Foundation

public struct SessionSummary: Sendable, Hashable, Identifiable {
    public let id: String
    public let folder: String
    public let title: String
    public let lastActivity: Date
    public let filePath: String

    public init(id: String, folder: String, title: String, lastActivity: Date, filePath: String) {
        self.id = id
        self.folder = folder
        self.title = title
        self.lastActivity = lastActivity
        self.filePath = filePath
    }
}

public actor SessionIndex {
    private struct Entry: Equatable {
        let id: String
        let size: Int
        let modified: Date
        let contents: SessionFileContents?
    }

    private let projectsPath: String
    private var entries: [String: Entry] = [:]

    public init(claudeConfigDirectory: URL) {
        projectsPath = RealPath.resolve(claudeConfigDirectory.appendingPathComponent("projects", isDirectory: true).path)
    }

    public func refresh() -> [SessionSummary] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: projectsPath)) ?? []
        var present = Set<String>()
        for name in names where !name.hasPrefix(".") {
            let directory = projectsPath + "/" + name
            guard Self.directoryExists(directory) else { continue }
            present.insert(directory)
            scanDirectory(directory)
        }
        entries = entries.filter { present.contains(($0.key as NSString).deletingLastPathComponent) }
        return summaries()
    }

    public func update(paths: [String]) -> [SessionSummary]? {
        let before = entries
        for path in Set(paths) where path.hasPrefix(projectsPath + "/") {
            let parts = path.dropFirst(projectsPath.count + 1).split(separator: "/")
            switch parts.count {
            case 1: scanDirectory(path)
            case 2: updateFile(path, directoryName: String(parts[0]))
            default: continue
            }
        }
        return entries == before ? nil : summaries()
    }

    private func scanDirectory(_ directory: String) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
        let directoryName = (directory as NSString).lastPathComponent
        var present = Set<String>()
        for name in names {
            let path = directory + "/" + name
            if updateFile(path, directoryName: directoryName) { present.insert(path) }
        }
        let prefix = directory + "/"
        entries = entries.filter { !$0.key.hasPrefix(prefix) || present.contains($0.key) }
    }

    @discardableResult
    private func updateFile(_ path: String, directoryName: String) -> Bool {
        let name = (path as NSString).lastPathComponent
        guard name.hasSuffix(".jsonl") else { return false }
        let id = String(name.dropLast(".jsonl".count))
        guard SessionID.isValid(id) else { return false }
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path),
              attributes[.type] as? FileAttributeType == .typeRegular else {
            entries[path] = nil
            return false
        }
        let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
        let modified = attributes[.modificationDate] as? Date ?? .distantPast
        if let entry = entries[path], entry.size == size, entry.modified == modified { return true }
        let contents = try? SessionFileReader.read(url: URL(fileURLWithPath: path), projectDirectoryName: directoryName)
        entries[path] = Entry(id: id, size: size, modified: modified, contents: contents)
        return true
    }

    private func summaries() -> [SessionSummary] {
        var folderExists: [String: Bool] = [:]
        var result: [SessionSummary] = []
        for (path, entry) in entries {
            guard let contents = entry.contents, !contents.isHeadless, let folder = contents.folder,
                  let title = contents.title else { continue }
            let exists = folderExists[folder] ?? Self.directoryExists(folder)
            folderExists[folder] = exists
            guard exists else { continue }
            result.append(SessionSummary(
                id: entry.id,
                folder: folder,
                title: title,
                lastActivity: contents.lastMessageAt ?? entry.modified,
                filePath: path
            ))
        }
        return result
    }

    private static func directoryExists(_ path: String) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
    }
}
