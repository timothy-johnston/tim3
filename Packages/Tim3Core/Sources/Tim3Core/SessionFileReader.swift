import Foundation

public struct SessionFileContents: Sendable, Equatable {
    public var folder: String?
    public var entrypoint: String?
    public var customTitle: String?
    public var aiTitle: String?
    public var summary: String?
    public var firstPrompt: String?
    public var lastMessageAt: Date?

    public init(
        folder: String? = nil,
        entrypoint: String? = nil,
        customTitle: String? = nil,
        aiTitle: String? = nil,
        summary: String? = nil,
        firstPrompt: String? = nil,
        lastMessageAt: Date? = nil
    ) {
        self.folder = folder
        self.entrypoint = entrypoint
        self.customTitle = customTitle
        self.aiTitle = aiTitle
        self.summary = summary
        self.firstPrompt = firstPrompt
        self.lastMessageAt = lastMessageAt
    }

    public var title: String? {
        customTitle ?? aiTitle ?? summary ?? firstPrompt
    }

    public var isHeadless: Bool {
        entrypoint?.hasPrefix("sdk-") ?? false
    }
}

public enum SessionFileReader {
    static let headWindows = [64 * 1024, 512 * 1024, 4 * 1024 * 1024]
    static let tailWindows = [256 * 1024, 1024 * 1024, 4 * 1024 * 1024, 8 * 1024 * 1024]

    public static func read(url: URL, projectDirectoryName: String) throws -> SessionFileContents {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let size = try handle.seekToEnd()

        var contents = SessionFileContents()
        readHead(handle: handle, size: size, projectDirectoryName: projectDirectoryName, into: &contents)
        let tailReachedStart = readTail(handle: handle, size: size, into: &contents)
        if !tailReachedStart, contents.customTitle == nil {
            readTitlesFromHead(handle: handle, size: size, into: &contents)
        }
        contents.lastMessageAt = readLastMessageDate(handle: handle, size: size)
        return contents
    }

    private static func readHead(
        handle: FileHandle,
        size: UInt64,
        projectDirectoryName: String,
        into contents: inout SessionFileContents
    ) {
        for window in headWindows {
            let length = Int(min(UInt64(window), size))
            guard let data = read(handle: handle, offset: 0, length: length) else { return }
            let reachesEnd = UInt64(length) == size
            var lines = data.split(separator: newline, omittingEmptySubsequences: true)
            if !reachesEnd, !lines.isEmpty { lines.removeLast() }

            var firstFolder: String?
            var matchingFolder: String?
            var entrypoint: String?
            var firstPrompt: String?
            var summary: String?
            for line in lines {
                if firstFolder == nil || matchingFolder == nil, let cwd = stringValue(forKey: "cwd", in: line) {
                    if firstFolder == nil { firstFolder = cwd }
                    if matchingFolder == nil, ProjectPath.encode(cwd) == projectDirectoryName { matchingFolder = cwd }
                }
                if entrypoint == nil { entrypoint = stringValue(forKey: "entrypoint", in: line) }
                if firstPrompt == nil { firstPrompt = userPrompt(in: line) }
                if summary == nil, line.range(of: summaryMarker) != nil {
                    summary = titleValue(in: line, type: "summary", key: "summary")
                }
                if matchingFolder != nil, entrypoint != nil, firstPrompt != nil { break }
            }

            contents.folder = matchingFolder ?? firstFolder
            contents.entrypoint = entrypoint
            contents.firstPrompt = firstPrompt
            contents.summary = summary
            if reachesEnd || (matchingFolder != nil && firstPrompt != nil) { return }
        }
    }

    private static func readTail(handle: FileHandle, size: UInt64, into contents: inout SessionFileContents) -> Bool {
        for window in tailWindows {
            let length = Int(min(UInt64(window), size))
            let offset = size - UInt64(length)
            guard let data = read(handle: handle, offset: offset, length: length) else { return false }
            let lines = offset > 0 ? afterFirstNewline(data) : data[...]

            let customTitle = lastTitle(in: lines, marker: customTitleMarker, type: "custom-title", key: "customTitle")
            let aiTitle = lastTitle(in: lines, marker: aiTitleMarker, type: "ai-title", key: "aiTitle")
            let summary = lastTitle(in: lines, marker: summaryMarker, type: "summary", key: "summary")

            contents.customTitle = customTitle ?? contents.customTitle
            contents.aiTitle = aiTitle ?? contents.aiTitle
            contents.summary = summary ?? contents.summary
            if offset == 0 { return true }
            if customTitle != nil || aiTitle != nil || summary != nil { return false }
        }
        return false
    }

    private static func readLastMessageDate(handle: FileHandle, size: UInt64) -> Date? {
        for window in tailWindows {
            let length = Int(min(UInt64(window), size))
            let offset = size - UInt64(length)
            guard let data = read(handle: handle, offset: offset, length: length) else { return nil }
            let lines = offset > 0 ? afterFirstNewline(data) : data[...]
            for line in lines.split(separator: newline).reversed() {
                if let date = messageDate(in: line) { return date }
            }
            if offset == 0 { return nil }
        }
        return nil
    }

    private static func messageDate(in line: Data.SubSequence) -> Date? {
        guard line.range(of: userMarker) != nil || line.range(of: assistantMarker) != nil,
              let object = object(in: line),
              ["user", "assistant"].contains(object["type"] as? String),
              object["isMeta"] as? Bool != true, object["isSidechain"] as? Bool != true,
              let timestamp = object["timestamp"] as? String else { return nil }
        return ClaudeTimestamp.parse(timestamp)
    }

    private static func readTitlesFromHead(handle: FileHandle, size: UInt64, into contents: inout SessionFileContents) {
        let length = Int(min(UInt64(headWindows[headWindows.count - 1]), size))
        guard let data = read(handle: handle, offset: 0, length: length) else { return }
        let lines = data[..<(data.lastIndex(of: newline) ?? data.startIndex)]
        contents.customTitle = lastTitle(in: lines, marker: customTitleMarker, type: "custom-title", key: "customTitle")
        if contents.aiTitle == nil {
            contents.aiTitle = lastTitle(in: lines, marker: aiTitleMarker, type: "ai-title", key: "aiTitle")
        }
    }

    private static let newline = UInt8(ascii: "\n")
    private static let customTitleMarker = Data(#""type":"custom-title""#.utf8)
    private static let aiTitleMarker = Data(#""type":"ai-title""#.utf8)
    private static let summaryMarker = Data(#""type":"summary""#.utf8)
    private static let userMarker = Data(#""type":"user""#.utf8)
    private static let assistantMarker = Data(#""type":"assistant""#.utf8)

    private static func read(handle: FileHandle, offset: UInt64, length: Int) -> Data? {
        do {
            try handle.seek(toOffset: offset)
            return try handle.read(upToCount: length)
        } catch {
            return nil
        }
    }

    private static func afterFirstNewline(_ data: Data) -> Data.SubSequence {
        guard let index = data.firstIndex(of: newline) else { return data[data.endIndex...] }
        return data[data.index(after: index)...]
    }

    private static func lastTitle(in data: Data.SubSequence, marker: Data, type: String, key: String) -> String? {
        var searchEnd = data.endIndex
        while searchEnd > data.startIndex,
              let match = data.range(of: marker, options: .backwards, in: data.startIndex..<searchEnd) {
            let lineStart = data[..<match.lowerBound].lastIndex(of: newline).map { data.index(after: $0) } ?? data.startIndex
            let lineEnd = data[match.upperBound...].firstIndex(of: newline) ?? data.endIndex
            if let value = titleValue(in: data[lineStart..<lineEnd], type: type, key: key) { return value }
            searchEnd = lineStart
        }
        return nil
    }

    private static func object(in line: Data.SubSequence) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: Data(line))) as? [String: Any]
    }

    private static func titleValue(in line: Data.SubSequence, type: String, key: String) -> String? {
        guard let object = object(in: line), object["type"] as? String == type else { return nil }
        guard let value = object[key] as? String else { return nil }
        return TitleText.clean(value)
    }

    private static func userPrompt(in line: Data.SubSequence) -> String? {
        guard line.range(of: userMarker) != nil, let object = object(in: line) else { return nil }
        guard object["type"] as? String == "user" else { return nil }
        if object["isMeta"] as? Bool == true || object["isSidechain"] as? Bool == true { return nil }
        guard let message = object["message"] as? [String: Any] else { return nil }

        let texts: [String]
        if let text = message["content"] as? String {
            texts = [text]
        } else if let blocks = message["content"] as? [[String: Any]] {
            texts = blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
        } else {
            texts = []
        }

        for text in texts {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("<") { continue }
            return TitleText.clean(trimmed)
        }
        return nil
    }

    static func stringValue(forKey key: String, in line: Data.SubSequence) -> String? {
        let marker = Data("\"\(key)\":\"".utf8)
        guard let range = line.range(of: marker) else { return nil }
        var bytes: [UInt8] = []
        var index = range.upperBound
        var escaped = false
        while index < line.endIndex {
            let byte = line[index]
            if escaped {
                bytes.append(UInt8(ascii: "\\"))
                bytes.append(byte)
                escaped = false
            } else if byte == UInt8(ascii: "\\") {
                escaped = true
            } else if byte == UInt8(ascii: "\"") {
                let literal = Data([UInt8(ascii: "\"")] + bytes + [UInt8(ascii: "\"")])
                return (try? JSONSerialization.jsonObject(with: literal, options: .fragmentsAllowed)) as? String
            } else {
                bytes.append(byte)
            }
            index = line.index(after: index)
        }
        return nil
    }
}

enum ClaudeTimestamp {
    static func parse(_ text: String) -> Date? {
        if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(text) { return date }
        return try? Date.ISO8601FormatStyle().parse(text)
    }
}

public enum TitleText {
    public static let maximumLength = 200

    public static func clean(_ text: String) -> String? {
        let collapsed = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !collapsed.isEmpty else { return nil }
        return String(collapsed.prefix(maximumLength))
    }
}
