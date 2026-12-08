import Foundation

public struct FileActivity: Identifiable, Hashable, Sendable {
    public let path: String
    public internal(set) var edits: Int
    public internal(set) var reads: Int
    public internal(set) var lastTouched: Date

    public var id: String { path }
}

public struct SessionActivity: Equatable, Sendable {
    public private(set) var files: [String: FileActivity] = [:]

    public init() {}

    public var changed: [FileActivity] {
        Self.newestFirst(files.values.filter { $0.edits > 0 })
    }

    public var read: [FileActivity] {
        Self.newestFirst(files.values.filter { $0.edits == 0 })
    }

    mutating func record(_ path: String, isEdit: Bool, at date: Date) {
        var file = files[path] ?? FileActivity(path: path, edits: 0, reads: 0, lastTouched: date)
        if isEdit {
            file.edits += 1
        } else {
            file.reads += 1
        }
        file.lastTouched = max(file.lastTouched, date)
        files[path] = file
    }

    private static func newestFirst(_ files: [FileActivity]) -> [FileActivity] {
        files.sorted { lhs, rhs in
            lhs.lastTouched != rhs.lastTouched ? lhs.lastTouched > rhs.lastTouched : lhs.path < rhs.path
        }
    }
}

public struct SessionActivityReader: Sendable {
    public private(set) var activity = SessionActivity()
    private var offset: UInt64 = 0
    private var calls: [String: Call] = [:]

    private struct Call: Sendable {
        let path: String
        let isEdit: Bool
    }

    private static let marker = Data(#""tool_"#.utf8)

    public init() {}

    @discardableResult
    public mutating func update(from url: URL) throws -> Bool {
        var sawResult = false
        guard let next = try JSONLines.read(url, from: offset, containing: Self.marker, { line in
            if readLine(line) { sawResult = true }
        }) else {
            self = SessionActivityReader()
            return try update(from: url)
        }
        offset = next
        return sawResult
    }

    private mutating func readLine(_ line: Data) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let message = object["message"] as? [String: Any],
              let content = message["content"] as? [Any] else { return false }
        let date = Self.date(object["timestamp"] as? String)
        var sawResult = false
        for case let block as [String: Any] in content {
            switch block["type"] as? String {
            case "tool_use":
                guard let id = block["id"] as? String, let name = block["name"] as? String,
                      let input = block["input"] as? [String: Any],
                      let call = Self.call(name: name, input: input) else { continue }
                calls[id] = call
            case "tool_result":
                sawResult = true
                guard let id = block["tool_use_id"] as? String, let call = calls.removeValue(forKey: id),
                      block["is_error"] as? Bool != true else { continue }
                activity.record(call.path, isEdit: call.isEdit, at: date)
            default:
                continue
            }
        }
        return sawResult
    }

    private static func call(name: String, input: [String: Any]) -> Call? {
        guard let path = input["file_path"] as? String, path.hasPrefix("/") else { return nil }
        let standardized = (path as NSString).standardizingPath
        switch name {
        case "Read": return Call(path: standardized, isEdit: false)
        case "Edit", "Write": return Call(path: standardized, isEdit: true)
        default: return nil
        }
    }

    private static func date(_ text: String?) -> Date {
        text.flatMap(ClaudeTimestamp.parse) ?? .distantPast
    }
}
