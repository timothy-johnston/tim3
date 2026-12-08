import Foundation
import UniformTypeIdentifiers

public enum SafeFile {
    public static func canOpen(_ url: URL) -> Bool {
        guard url.isFileURL else { return false }
        let target = url.standardizedFileURL.resolvingSymlinksInPath()
        guard let values = try? target.resourceValues(forKeys: [
            .contentTypeKey, .isDirectoryKey, .isExecutableKey, .isRegularFileKey,
        ]) else { return false }
        let isDirectory = values.isDirectory == true
        guard isDirectory || values.isRegularFile == true else { return false }
        if unsafeExtensions.contains(target.pathExtension.lowercased()) { return false }
        if let type = values.contentType, unsafeTypes.contains(where: { type.conforms(to: $0) }) { return false }
        return isDirectory || values.isExecutable != true
    }

    private static let unsafeExtensions: Set<String> = [
        "action", "app", "applescript", "class", "command", "desktop", "inetloc", "jar", "mobileconfig",
        "mpkg", "pkg", "scpt", "terminal", "tool", "url", "webloc", "workflow",
    ]

    private static let unsafeTypes: [UTType] = [.application, .executable, .script]
}
