import Foundation
import Tim3Core

struct AppPaths {
    static let installedBundleIdentifier = "io.github.timothy-johnston.tim3"

    let claudeConfigDirectory: URL
    let supportDirectory: URL
    let testShell: String?
    let testOpenLog: URL?
    let resourcesDirectory: URL

    static func current(environment: [String: String] = ProcessInfo.processInfo.environment) -> AppPaths {
        let fileManager = FileManager.default
        let applicationSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return AppPaths(
            claudeConfigDirectory: directory(environment["CLAUDE_CONFIG_DIR"])
                ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".claude", isDirectory: true),
            supportDirectory: directory(environment["TIM3_SUPPORT_DIR"])
                ?? applicationSupport.appendingPathComponent(supportFolderName, isDirectory: true),
            testShell: environment["TIM3_TEST_SHELL"].flatMap { $0.isEmpty ? nil : $0 },
            testOpenLog: directory(environment["TIM3_TEST_LOG_DIR"])?.appendingPathComponent("open.log"),
            resourcesDirectory: Bundle.main.resourceURL ?? Bundle.main.bundleURL
        )
    }

    func ghosttyPlanInputs(theme: TerminalTheme) -> GhosttyConfigPlan.Inputs {
        GhosttyConfigPlan.Inputs(
            theme: theme,
            tim3LightTheme: resourcesDirectory.appendingPathComponent("tim3-light"),
            tim3DarkTheme: resourcesDirectory.appendingPathComponent("tim3-dark"),
            bundledThemesDirectory: resourcesDirectory.appendingPathComponent("ghostty/themes", isDirectory: true),
            generatedDirectory: supportDirectory.appendingPathComponent("ghostty", isDirectory: true),
            testShell: testShell
        )
    }

    private static var supportFolderName: String {
        Bundle.main.bundleIdentifier == installedBundleIdentifier ? "tim3" : "tim3-dev"
    }

    private static func directory(_ value: String?) -> URL? {
        guard let value, !value.isEmpty else { return nil }
        return URL(fileURLWithPath: (value as NSString).expandingTildeInPath, isDirectory: true)
    }
}
