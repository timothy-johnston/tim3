import Foundation

public struct SessionRecap: Sendable, Equatable {
    public var recap: String?
    public var recapAt: Date?
    public var lastPrompt: String?
    public var lastReply: String?

    public init(recap: String? = nil, recapAt: Date? = nil, lastPrompt: String? = nil, lastReply: String? = nil) {
        self.recap = recap
        self.recapAt = recapAt
        self.lastPrompt = lastPrompt
        self.lastReply = lastReply
    }

    public var isEmpty: Bool {
        recap == nil && lastPrompt == nil && lastReply == nil
    }
}

public enum SessionRecapReader {
    static let maximumLength = 1000
    private static let newline = UInt8(ascii: "\n")
    private static let recapMarker = Data(#""subtype":"away_summary""#.utf8)
    private static let lastPromptMarker = Data(#""type":"last-prompt""#.utf8)
    private static let assistantMarker = Data(#""type":"assistant""#.utf8)

    public static func read(url: URL) throws -> SessionRecap {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let size = try handle.seekToEnd()
        var recap = SessionRecap()
        for window in SessionFileReader.tailWindows {
            let length = Int(min(UInt64(window), size))
            let offset = size - UInt64(length)
            try handle.seek(toOffset: offset)
            guard let data = try handle.read(upToCount: length) else { break }
            var lines = data.split(separator: newline)
            if offset > 0, !lines.isEmpty { lines.removeFirst() }
            recap = SessionRecap()
            for line in lines.reversed() {
                read(line, into: &recap)
                if recap.recap != nil, recap.lastPrompt != nil, recap.lastReply != nil { return recap }
            }
            if offset == 0 { break }
        }
        return recap
    }

    private static func read(_ line: Data.SubSequence, into recap: inout SessionRecap) {
        if recap.recap == nil, line.range(of: recapMarker) != nil, let object = object(line),
           object["subtype"] as? String == "away_summary", let content = object["content"] as? String {
            recap.recap = clean(withoutHint(content))
            recap.recapAt = (object["timestamp"] as? String).flatMap(ClaudeTimestamp.parse)
        } else if recap.lastPrompt == nil, line.range(of: lastPromptMarker) != nil, let object = object(line),
                  object["type"] as? String == "last-prompt", let prompt = object["lastPrompt"] as? String {
            recap.lastPrompt = clean(prompt)
        } else if recap.lastReply == nil, line.range(of: assistantMarker) != nil, let object = object(line),
                  object["type"] as? String == "assistant", object["isSidechain"] as? Bool != true,
                  let message = object["message"] as? [String: Any],
                  let blocks = message["content"] as? [[String: Any]] {
            let text = blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
            recap.lastReply = clean(text.joined(separator: " "))
        }
    }

    private static func withoutHint(_ text: String) -> String {
        guard let range = text.range(of: "(turn off recaps", options: .backwards) else { return text }
        return String(text[..<range.lowerBound])
    }

    private static func object(_ line: Data.SubSequence) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: Data(line))) as? [String: Any]
    }

    private static func clean(_ text: String) -> String? {
        let collapsed = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !collapsed.isEmpty else { return nil }
        return collapsed.count > maximumLength ? String(collapsed.prefix(maximumLength)) + "…" : collapsed
    }
}
