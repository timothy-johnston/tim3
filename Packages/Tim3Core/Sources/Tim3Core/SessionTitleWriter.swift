import Foundation

public enum SessionTitleWriter {
    public static func append(title: String, sessionID: String, toFileAt path: String) throws {
        var data = try line(title: title, sessionID: sessionID)
        let descriptor = open(path, O_RDWR | O_APPEND)
        guard descriptor >= 0 else { throw currentError() }
        defer { close(descriptor) }
        if endsWithoutNewline(descriptor) {
            data.insert(UInt8(ascii: "\n"), at: 0)
        }
        let written = data.withUnsafeBytes { write(descriptor, $0.baseAddress, $0.count) }
        guard written == data.count else { throw currentError() }
    }

    static func line(title: String, sessionID: String) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var data = try encoder.encode(Entry(type: "custom-title", customTitle: title, sessionId: sessionID))
        data.append(UInt8(ascii: "\n"))
        return data
    }

    private static func endsWithoutNewline(_ descriptor: Int32) -> Bool {
        let size = lseek(descriptor, 0, SEEK_END)
        guard size > 0 else { return false }
        var byte: UInt8 = 0
        guard pread(descriptor, &byte, 1, size - 1) == 1 else { return false }
        return byte != UInt8(ascii: "\n")
    }

    private static func currentError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    private struct Entry: Encodable {
        let type: String
        let customTitle: String
        let sessionId: String
    }
}
