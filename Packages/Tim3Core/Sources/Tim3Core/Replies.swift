import Foundation

public struct ReplyReader: Sendable {
    private static let marker = Data(#""end_turn""#.utf8)

    private var offset: UInt64

    public init(startingAtEndOf path: String?) {
        offset = path.flatMap(JSONLines.fileSize) ?? 0
    }

    public mutating func update(from url: URL) throws -> Bool {
        var replied = false
        guard let next = try JSONLines.read(url, from: offset, containing: Self.marker, { line in
            if Self.isFinishedReply(line) { replied = true }
        }) else {
            self = ReplyReader(startingAtEndOf: url.path)
            return false
        }
        offset = next
        return replied
    }

    private static func isFinishedReply(_ line: Data) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              object["type"] as? String == "assistant",
              object["isSidechain"] as? Bool != true,
              let message = object["message"] as? [String: Any] else { return false }
        return message["stop_reason"] as? String == "end_turn"
    }
}

public actor ReplyTracker {
    private var readers: [String: ReplyReader] = [:]

    public init() {}

    public func watch(_ sessionIDs: Set<String>, knownFiles: [String: String]) {
        readers = readers.filter { sessionIDs.contains($0.key) }
        for sessionID in sessionIDs where readers[sessionID] == nil {
            readers[sessionID] = ReplyReader(startingAtEndOf: knownFiles[sessionID])
        }
    }

    public func sessionsWithNewReplies(in paths: [String]) -> Set<String> {
        var replied = Set<String>()
        for path in paths where path.hasSuffix(".jsonl") {
            let sessionID = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
            guard var reader = readers[sessionID] else { continue }
            if (try? reader.update(from: URL(fileURLWithPath: path))) == true {
                replied.insert(sessionID)
            }
            readers[sessionID] = reader
        }
        return replied
    }
}
