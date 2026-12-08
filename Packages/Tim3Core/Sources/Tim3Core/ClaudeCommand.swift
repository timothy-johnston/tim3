import Foundation

public enum ClaudeCommand {
    public static func newSession() -> String {
        "claude\n"
    }

    public static func resume(sessionID: String) -> String? {
        guard SessionID.isValid(sessionID) else { return nil }
        return "claude --resume \(sessionID)\n"
    }
}

public enum SessionID {
    public static func isValid(_ value: String) -> Bool {
        guard value.count == 36, let uuid = UUID(uuidString: value) else { return false }
        return uuid.uuidString.lowercased() == value.lowercased()
    }
}
