import Foundation
import Tim3Core

@Observable
final class Terminal: Identifiable {
    let id = UUID()
    let folder: String
    let createdAt = Date()
    var sessionID: String?
    var hasNewReply = false
    var isWorking = false
    @ObservationIgnored let view: TerminalSurfaceView

    init(folder: String, sessionID: String?, view: TerminalSurfaceView) {
        self.folder = folder
        self.sessionID = sessionID
        self.view = view
    }

    var live: LiveTerminal {
        LiveTerminal(id: id, folder: folder, sessionID: sessionID, createdAt: createdAt, hasNewReply: hasNewReply, isWorking: isWorking)
    }
}
