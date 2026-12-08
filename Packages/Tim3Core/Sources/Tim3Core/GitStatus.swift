import Foundation

public enum GitStatus {
    public static func changedFiles(in folder: String) -> [String]? {
        guard let rootOutput = run(["-C", folder, "rev-parse", "--show-toplevel"]) else { return nil }
        let root = String(decoding: rootOutput, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard root.hasPrefix("/"),
              let output = run(["-C", root, "status", "--porcelain=v1", "-z", "--untracked-files=normal", "--ignore-submodules=all"])
        else { return nil }
        return parse(output).map { root + "/" + $0 }
    }

    static func parse(_ output: Data) -> [String] {
        let fields = output.split(separator: 0).map { String(decoding: $0, as: UTF8.self) }
        var paths: [String] = []
        var index = 0
        while index < fields.count {
            let field = fields[index]
            index += 1
            guard field.count > 3 else { continue }
            let status = field.prefix(2)
            paths.append(String(field.dropFirst(3)))
            if status.contains("R") || status.contains("C") {
                index += 1
            }
        }
        return paths
    }

    private static func run(_ arguments: [String]) -> Data? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["--no-optional-locks", "-c", "core.fsmonitor=false"] + arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? data : nil
    }
}
