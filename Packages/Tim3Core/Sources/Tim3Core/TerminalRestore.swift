import Foundation

public struct TerminalLaunch: Equatable, Sendable {
    public let folder: String
    public let input: String
    public let sessionID: String?
    public let isSelected: Bool
}

public enum TerminalRestore {
    public static func launches(_ saved: [OpenTerminal], sessions: [String: SessionSummary]) -> [TerminalLaunch] {
        var resumed = Set<String>()
        var launches: [TerminalLaunch] = []
        for terminal in saved {
            if let sessionID = terminal.sessionID, let session = sessions[sessionID],
               let input = ClaudeCommand.resume(sessionID: sessionID) {
                guard resumed.insert(sessionID).inserted else { continue }
                launches.append(TerminalLaunch(
                    folder: session.folder,
                    input: input,
                    sessionID: sessionID,
                    isSelected: terminal.isSelected
                ))
            } else if folderExists(terminal.folder) {
                launches.append(TerminalLaunch(
                    folder: terminal.folder,
                    input: ClaudeCommand.newSession(),
                    sessionID: nil,
                    isSelected: terminal.isSelected
                ))
            }
        }
        return launches
    }

    private static func folderExists(_ path: String) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
    }
}
