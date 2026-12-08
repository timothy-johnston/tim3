import Foundation

public enum Appearance: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark
}

public enum TerminalTheme: String, Codable, CaseIterable, Sendable {
    case tim3
    case catppuccinMocha
    case tokyoNight
    case catppuccinLatte
    case rosePineDawn
    case ghostty

    public var displayName: String {
        switch self {
        case .tim3: "tim3"
        case .catppuccinMocha: "Catppuccin Mocha"
        case .tokyoNight: "Tokyo Night"
        case .catppuccinLatte: "Catppuccin Latte"
        case .rosePineDawn: "Rosé Pine Dawn"
        case .ghostty: "Use my Ghostty config"
        }
    }

    public var bundledThemeName: String? {
        switch self {
        case .tim3, .ghostty: nil
        case .catppuccinMocha: "Catppuccin Mocha"
        case .tokyoNight: "TokyoNight"
        case .catppuccinLatte: "Catppuccin Latte"
        case .rosePineDawn: "Rose Pine Dawn"
        }
    }

    public static let curated: [TerminalTheme] = [.catppuccinMocha, .tokyoNight, .catppuccinLatte, .rosePineDawn]
}

public struct OpenTerminal: Codable, Equatable, Sendable {
    public var folder: String
    public var sessionID: String?
    public var isSelected: Bool

    public init(folder: String, sessionID: String?, isSelected: Bool) {
        self.folder = folder
        self.sessionID = sessionID
        self.isSelected = isSelected
    }
}

public struct Tim3Settings: Codable, Equatable, Sendable {
    public var appearance: Appearance
    public var terminalTheme: TerminalTheme
    public var sessionNames: [String: String]
    public var collapsedFolders: Set<String>
    public var lastFolder: String?
    public var defaultFolder: String?
    public var claudeFolder: String?
    public var openTerminals: [OpenTerminal]
    public var pinnedSessions: Set<String>
    public var archivedSessions: Set<String>
    public var expandedArchives: Set<String>
    public var pinnedCollapsed: Bool
    public var showsSessionFiles: Bool
    public var asksBeforeStopping: Bool

    public init(
        appearance: Appearance = .system,
        terminalTheme: TerminalTheme = .tim3,
        sessionNames: [String: String] = [:],
        collapsedFolders: Set<String> = [],
        lastFolder: String? = nil,
        defaultFolder: String? = nil,
        claudeFolder: String? = nil,
        openTerminals: [OpenTerminal] = [],
        pinnedSessions: Set<String> = [],
        archivedSessions: Set<String> = [],
        expandedArchives: Set<String> = [],
        pinnedCollapsed: Bool = false,
        showsSessionFiles: Bool = false,
        asksBeforeStopping: Bool = true
    ) {
        self.appearance = appearance
        self.terminalTheme = terminalTheme
        self.sessionNames = sessionNames
        self.collapsedFolders = collapsedFolders
        self.lastFolder = lastFolder
        self.defaultFolder = defaultFolder
        self.claudeFolder = claudeFolder
        self.openTerminals = openTerminals
        self.pinnedSessions = pinnedSessions
        self.archivedSessions = archivedSessions
        self.expandedArchives = expandedArchives
        self.pinnedCollapsed = pinnedCollapsed
        self.showsSessionFiles = showsSessionFiles
        self.asksBeforeStopping = asksBeforeStopping
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        appearance = (try? container.decode(Appearance.self, forKey: .appearance)) ?? .system
        terminalTheme = (try? container.decode(TerminalTheme.self, forKey: .terminalTheme)) ?? .tim3
        sessionNames = (try? container.decode([String: String].self, forKey: .sessionNames)) ?? [:]
        collapsedFolders = (try? container.decode(Set<String>.self, forKey: .collapsedFolders)) ?? []
        lastFolder = try? container.decode(String.self, forKey: .lastFolder)
        defaultFolder = try? container.decode(String.self, forKey: .defaultFolder)
        claudeFolder = try? container.decode(String.self, forKey: .claudeFolder)
        openTerminals = (try? container.decode([OpenTerminal].self, forKey: .openTerminals)) ?? []
        pinnedSessions = (try? container.decode(Set<String>.self, forKey: .pinnedSessions)) ?? []
        archivedSessions = (try? container.decode(Set<String>.self, forKey: .archivedSessions)) ?? []
        expandedArchives = (try? container.decode(Set<String>.self, forKey: .expandedArchives)) ?? []
        pinnedCollapsed = (try? container.decode(Bool.self, forKey: .pinnedCollapsed)) ?? false
        showsSessionFiles = (try? container.decode(Bool.self, forKey: .showsSessionFiles)) ?? false
        asksBeforeStopping = (try? container.decode(Bool.self, forKey: .asksBeforeStopping)) ?? true
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(appearance, forKey: .appearance)
        try container.encode(terminalTheme, forKey: .terminalTheme)
        try container.encode(sessionNames, forKey: .sessionNames)
        try container.encode(collapsedFolders.sorted(), forKey: .collapsedFolders)
        try container.encodeIfPresent(lastFolder, forKey: .lastFolder)
        try container.encodeIfPresent(defaultFolder, forKey: .defaultFolder)
        try container.encodeIfPresent(claudeFolder, forKey: .claudeFolder)
        try container.encode(openTerminals, forKey: .openTerminals)
        try container.encode(pinnedSessions.sorted(), forKey: .pinnedSessions)
        try container.encode(archivedSessions.sorted(), forKey: .archivedSessions)
        try container.encode(expandedArchives.sorted(), forKey: .expandedArchives)
        try container.encode(pinnedCollapsed, forKey: .pinnedCollapsed)
        try container.encode(showsSessionFiles, forKey: .showsSessionFiles)
        try container.encode(asksBeforeStopping, forKey: .asksBeforeStopping)
    }

    private enum CodingKeys: String, CodingKey {
        case appearance
        case terminalTheme
        case sessionNames
        case collapsedFolders
        case lastFolder
        case defaultFolder
        case claudeFolder
        case openTerminals
        case pinnedSessions
        case archivedSessions
        case expandedArchives
        case pinnedCollapsed
        case showsSessionFiles
        case asksBeforeStopping
    }
}

public struct SettingsStore: Sendable {
    public let fileURL: URL

    public init(supportDirectory: URL) {
        fileURL = supportDirectory.appendingPathComponent("tim3.json")
    }

    public func load() -> Tim3Settings {
        guard let data = try? Data(contentsOf: fileURL) else { return Tim3Settings() }
        return (try? JSONDecoder().decode(Tim3Settings.self, from: data)) ?? Tim3Settings()
    }

    public func save(_ settings: Tim3Settings) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(settings)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: fileURL, options: .atomic)
    }
}
