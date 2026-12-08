import Foundation

public enum SessionSearch {
    public static func results(_ rows: [SidebarRow], query: String) -> [SidebarRow] {
        let terms = query.split(whereSeparator: \.isWhitespace)
        let matches = rows.filter { row in
            let text = row.title + " " + ProjectPath.displayName(row.folder)
            return terms.allSatisfy { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
        return matches.sorted { lhs, rhs in
            if lhs.lastActivity != rhs.lastActivity { return lhs.lastActivity > rhs.lastActivity }
            return String(describing: lhs.id) < String(describing: rhs.id)
        }
    }
}
