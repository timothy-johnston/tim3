import Foundation

struct TemporaryDirectory {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("tim3-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func remove() {
        try? FileManager.default.removeItem(at: url)
    }

    func makeFolder(_ name: String) throws -> String {
        let folder = url.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.path
    }
}

enum Line {
    static func json(_ object: [String: Any]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }

    static func attachment(cwd: String, entrypoint: String = "cli") -> String {
        json(["type": "attachment", "cwd": cwd, "entrypoint": entrypoint, "sessionId": "s", "attachment": ["x": 1]])
    }

    static func user(_ text: String, cwd: String, entrypoint: String = "cli", isMeta: Bool = false) -> String {
        json([
            "type": "user", "cwd": cwd, "entrypoint": entrypoint, "isSidechain": false, "isMeta": isMeta,
            "message": ["role": "user", "content": text],
        ])
    }

    static func userBlocks(_ texts: [String], cwd: String) -> String {
        json([
            "type": "user", "cwd": cwd, "entrypoint": "cli", "isSidechain": false,
            "message": ["role": "user", "content": texts.map { ["type": "text", "text": $0] }],
        ])
    }

    static func assistant(_ text: String, cwd: String) -> String {
        json([
            "type": "assistant", "cwd": cwd, "entrypoint": "cli",
            "message": ["role": "assistant", "content": [["type": "text", "text": text]]],
        ])
    }

    static func stamped(_ line: String, _ timestamp: String, _ extra: [String: Any] = [:]) -> String {
        var object = try! JSONSerialization.jsonObject(with: Data(line.utf8)) as! [String: Any]
        object["timestamp"] = timestamp
        object.merge(extra) { $1 }
        return json(object)
    }

    static func aiTitle(_ title: String) -> String {
        json(["type": "ai-title", "aiTitle": title, "sessionId": "s"])
    }

    static func customTitle(_ title: String) -> String {
        json(["type": "custom-title", "customTitle": title, "sessionId": "s"])
    }

    static func summary(_ text: String) -> String {
        json(["type": "summary", "summary": text, "leafUuid": "x"])
    }

    static func lastPrompt(_ text: String) -> String {
        json(["type": "last-prompt", "lastPrompt": text, "sessionId": "s"])
    }
}

struct ClaudeConfigFixture {
    let root: TemporaryDirectory
    var configDirectory: URL { root.url.appendingPathComponent("claude", isDirectory: true) }

    init() throws {
        root = try TemporaryDirectory()
        try FileManager.default.createDirectory(
            at: configDirectory.appendingPathComponent("projects"),
            withIntermediateDirectories: true
        )
    }

    @discardableResult
    func writeSession(
        id: String = UUID().uuidString.lowercased(),
        folder: String,
        projectDirectoryName: String? = nil,
        lines: [String],
        modified: Date? = nil
    ) throws -> URL {
        let directory = configDirectory
            .appendingPathComponent("projects", isDirectory: true)
            .appendingPathComponent(projectDirectoryName ?? encode(folder), isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("\(id).jsonl")
        try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: file)
        if let modified {
            try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
        }
        return file
    }

    private func encode(_ path: String) -> String {
        String(path.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
    }
}
