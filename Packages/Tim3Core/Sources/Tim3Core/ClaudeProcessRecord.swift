import Foundation

public struct ClaudeProcessRecord: Decodable, Equatable, Sendable {
    public let pid: Int32
    public let sessionId: String
    public let cwd: String?

    public static func load(pid: Int32, claudeConfigDirectory: URL) -> ClaudeProcessRecord? {
        let url = claudeConfigDirectory
            .appendingPathComponent("sessions", isDirectory: true)
            .appendingPathComponent("\(pid).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        guard let record = try? JSONDecoder().decode(ClaudeProcessRecord.self, from: data) else { return nil }
        guard record.pid == pid, SessionID.isValid(record.sessionId) else { return nil }
        return record
    }
}
