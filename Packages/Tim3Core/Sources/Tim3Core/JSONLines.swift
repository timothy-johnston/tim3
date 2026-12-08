import Foundation

enum JSONLines {
    private static let chunkSize = 4 << 20
    private static let newline = Data([UInt8(ascii: "\n")])

    static func fileSize(_ path: String) -> UInt64? {
        (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.uint64Value
    }

    static func read(
        _ url: URL,
        from offset: UInt64,
        containing marker: Data,
        _ body: (Data) -> Void
    ) throws -> UInt64? {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard try handle.seekToEnd() >= offset else { return nil }
        try handle.seek(toOffset: offset)
        var next = offset
        var buffer = Data()
        while let chunk = try handle.read(upToCount: chunkSize), !chunk.isEmpty {
            buffer.append(chunk)
            var start = buffer.startIndex
            while let end = buffer.range(of: newline, in: start..<buffer.endIndex)?.lowerBound {
                let line = buffer[start..<end]
                if line.range(of: marker) != nil { body(line) }
                start = end + 1
            }
            next += UInt64(start - buffer.startIndex)
            buffer.removeSubrange(buffer.startIndex..<start)
        }
        return next
    }
}
