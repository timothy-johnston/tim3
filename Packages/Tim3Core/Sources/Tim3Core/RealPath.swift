import Foundation

public enum RealPath {
    public static func resolve(_ path: String) -> String {
        if let resolved = realpath(path, nil) {
            defer { free(resolved) }
            return String(cString: resolved)
        }
        let parent = (path as NSString).deletingLastPathComponent
        guard !parent.isEmpty, parent != path else { return path }
        return (resolve(parent) as NSString).appendingPathComponent((path as NSString).lastPathComponent)
    }
}
