import Foundation

public enum TerminalLink: Equatable, Sendable {
    case web(URL)
    case file(URL)
    case confirm(URL)
    case none

    public static func resolve(_ text: String, folder: String, home: String = NSHomeDirectory()) -> TerminalLink {
        guard !text.isEmpty, !text.unicodeScalars.contains(where: isUnsafe) else { return .none }
        let url = URL(string: text)
        switch url?.scheme?.lowercased() {
        case "http", "https":
            guard let url, url.host?.isEmpty == false else { return .none }
            return .web(url)
        case "mailto":
            guard let url, !url.absoluteString.dropFirst("mailto:".count).isEmpty else { return .none }
            return .web(url)
        case "file":
            guard let url, url.query == nil, url.fragment == nil, url.host == nil || url.host == "" || url.host == "localhost"
            else { return .none }
            return existingFile(url.path, folder: folder, home: home).map(TerminalLink.file) ?? .none
        default:
            if let file = existingFile(text, folder: folder, home: home) { return .file(file) }
            if let url, url.scheme != nil { return .confirm(url) }
            return .none
        }
    }

    private static func existingFile(_ text: String, folder: String, home: String) -> URL? {
        for candidate in [text, withoutLineSuffix(text)] where !candidate.isEmpty {
            var path = candidate
            if path == "~" || path.hasPrefix("~/") {
                path = home + path.dropFirst()
            } else if !path.hasPrefix("/") {
                path = folder + "/" + path
            }
            let standardized = (path as NSString).standardizingPath
            if FileManager.default.fileExists(atPath: standardized) {
                return URL(fileURLWithPath: standardized)
            }
        }
        return nil
    }

    private static func withoutLineSuffix(_ text: String) -> String {
        var result = Substring(text)
        for _ in 0..<2 {
            guard let colon = result.lastIndex(of: ":") else { break }
            let digits = result[result.index(after: colon)...]
            guard !digits.isEmpty, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber) else { break }
            result = result[..<colon]
        }
        return String(result)
    }

    private static func isUnsafe(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x00...0x1F, 0x7F...0x9F, 0x061C, 0x200B...0x200F, 0x202A...0x202E, 0x2028...0x2029,
             0x2060, 0x2066...0x2069, 0xFEFF:
            true
        default:
            false
        }
    }
}
