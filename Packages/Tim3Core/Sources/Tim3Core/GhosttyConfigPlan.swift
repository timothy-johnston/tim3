import Foundation

public struct GhosttyConfigPlan: Equatable, Sendable {
    public enum Step: Equatable, Sendable {
        case file(URL)
        case userDefaultFiles
    }

    public struct Inputs: Equatable, Sendable {
        public var theme: TerminalTheme
        public var tim3LightTheme: URL
        public var tim3DarkTheme: URL
        public var bundledThemesDirectory: URL
        public var generatedDirectory: URL
        public var testShell: String?

        public init(
            theme: TerminalTheme,
            tim3LightTheme: URL,
            tim3DarkTheme: URL,
            bundledThemesDirectory: URL,
            generatedDirectory: URL,
            testShell: String?
        ) {
            self.theme = theme
            self.tim3LightTheme = tim3LightTheme
            self.tim3DarkTheme = tim3DarkTheme
            self.bundledThemesDirectory = bundledThemesDirectory
            self.generatedDirectory = generatedDirectory
            self.testShell = testShell
        }
    }

    public let steps: [Step]
    public let generatedFiles: [URL: String]

    public init(_ inputs: Inputs) {
        let baseFile = inputs.generatedDirectory.appendingPathComponent("base.ghostty")
        var baseLines = [
            "window-padding-x = 12",
            "window-padding-y = 8",
            "window-padding-balance = true",
        ]
        if inputs.theme == .tim3 {
            baseLines.append("theme = light:\(inputs.tim3LightTheme.path),dark:\(inputs.tim3DarkTheme.path)")
        }

        var steps: [Step] = [.file(baseFile), .userDefaultFiles]
        var generated = [baseFile: baseLines.joined(separator: "\n") + "\n"]

        if let name = inputs.theme.bundledThemeName {
            steps.append(.file(inputs.bundledThemesDirectory.appendingPathComponent(name)))
        }

        if let testShell = inputs.testShell {
            let testFile = inputs.generatedDirectory.appendingPathComponent("test.ghostty")
            generated[testFile] = "command = \(testShell)\nshell-integration = none\n"
            steps.append(.file(testFile))
        }

        self.steps = steps
        generatedFiles = generated
    }

    public func writeGeneratedFiles() throws {
        for (url, text) in generatedFiles {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data(text.utf8).write(to: url, options: .atomic)
        }
    }
}
