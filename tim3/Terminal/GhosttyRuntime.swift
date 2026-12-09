import AppKit
import GhosttyKit
import OSLog
import Tim3Core
import UniformTypeIdentifiers

nonisolated struct TerminalColor: Equatable, Sendable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }

    var hex: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    var isDark: Bool {
        0.299 * Double(red) + 0.587 * Double(green) + 0.114 * Double(blue) < 128
    }
}

final class GhosttyRuntime {
    static let logger = Logger(subsystem: "io.github.timothy-johnston.tim3", category: "ghostty")
    private static weak var current: GhosttyRuntime?
    private static var initialized = false

    private(set) var app: ghostty_app_t?
    private var config: ghostty_config_t?
    private var surfaces: [UInt: TerminalSurfaceView] = [:]
    private var colorScheme = GHOSTTY_COLOR_SCHEME_LIGHT
    private var planInputs: GhosttyConfigPlan.Inputs

    var onBackgroundChange: ((TerminalColor) -> Void)?
    var onOpenURL: ((String, UInt?) -> Void)?
    private(set) var background: TerminalColor?

    init?(planInputs: GhosttyConfigPlan.Inputs, dark: Bool) {
        self.planInputs = planInputs
        if !Self.initialized {
            var argv: [UnsafeMutablePointer<CChar>?] = [strdup(CommandLine.arguments.first ?? "tim3"), nil]
            guard ghostty_init(1, &argv) == GHOSTTY_SUCCESS else {
                Self.logger.error("ghostty_init failed")
                return nil
            }
            Self.initialized = true
        }

        guard let config = Self.makeConfig(planInputs) else { return nil }
        self.config = config

        var runtime = Self.makeRuntimeConfig()

        guard let app = ghostty_app_new(&runtime, config) else {
            Self.logger.error("ghostty_app_new failed")
            ghostty_config_free(config)
            return nil
        }
        self.app = app
        Self.current = self
        ghostty_app_set_focus(app, NSApp.isActive)
        updateBackground(from: config)
        setDark(dark)
    }

    isolated deinit {
        if let app { ghostty_app_free(app) }
        if let config { ghostty_config_free(config) }
    }

    func register(_ view: TerminalSurfaceView) {
        surfaces[view.key] = view
        ghostty_surface_set_color_scheme(view.surface, colorScheme)
    }

    func unregister(_ view: TerminalSurfaceView) {
        surfaces[view.key] = nil
    }

    func setFocused(_ focused: Bool) {
        guard let app else { return }
        ghostty_app_set_focus(app, focused)
    }

    func setDark(_ dark: Bool) {
        guard let app else { return }
        colorScheme = dark ? GHOSTTY_COLOR_SCHEME_DARK : GHOSTTY_COLOR_SCHEME_LIGHT
        ghostty_app_set_color_scheme(app, colorScheme)
        for view in surfaces.values {
            ghostty_surface_set_color_scheme(view.surface, colorScheme)
        }
    }

    func setTheme(_ theme: TerminalTheme) {
        planInputs.theme = theme
        reloadConfig()
    }

    func reloadConfig() {
        guard let app, let newConfig = Self.makeConfig(planInputs) else { return }
        ghostty_app_update_config(app, newConfig)
        if let config { ghostty_config_free(config) }
        config = newConfig
    }

    private func softReload(surfaceKey: UInt?) {
        guard let app, let config else { return }
        if let surfaceKey {
            guard let view = surfaces[surfaceKey] else { return }
            ghostty_surface_update_config(view.surface, config)
        } else {
            ghostty_app_update_config(app, config)
        }
    }

    private func updateBackground(from config: ghostty_config_t) {
        guard let color = Self.backgroundColor(of: config), color != background else { return }
        background = color
        onBackgroundChange?(color)
    }

    private func tick() {
        guard let app else { return }
        ghostty_app_tick(app)
    }

    private static func makeConfig(_ inputs: GhosttyConfigPlan.Inputs) -> ghostty_config_t? {
        let plan = GhosttyConfigPlan(inputs)
        do {
            try plan.writeGeneratedFiles()
        } catch {
            logger.error("could not write generated config: \(error.localizedDescription, privacy: .public)")
        }
        guard let config = ghostty_config_new() else { return nil }
        for step in plan.steps {
            switch step {
            case .file(let url):
                guard FileManager.default.fileExists(atPath: url.path) else { continue }
                ghostty_config_load_file(config, url.path)
            case .userDefaultFiles:
                ghostty_config_load_default_files(config)
                ghostty_config_load_recursive_files(config)
            }
        }
        ghostty_config_finalize(config)
        for index in 0..<ghostty_config_diagnostics_count(config) {
            let diagnostic = ghostty_config_get_diagnostic(config, index)
            if let message = diagnostic.message {
                logger.notice("config: \(String(cString: message), privacy: .public)")
            }
        }
        return config
    }

    nonisolated private static func backgroundColor(of config: ghostty_config_t) -> TerminalColor? {
        var color = ghostty_config_color_s()
        let key = "background"
        guard ghostty_config_get(config, &color, key, UInt(key.utf8.count)) else { return nil }
        return TerminalColor(red: color.r, green: color.g, blue: color.b)
    }

    nonisolated private static func makeRuntimeConfig() -> ghostty_runtime_config_s {
        ghostty_runtime_config_s(
            userdata: nil,
            supports_selection_clipboard: true,
            wakeup_cb: { _ in GhosttyRuntime.wakeup() },
            action_cb: { _, target, action in GhosttyRuntime.action(target: target, action: action) },
            read_clipboard_cb: { userdata, location, state, mimes, count, list in
                GhosttyRuntime.readClipboard(
                    userdata: userdata,
                    location: location,
                    state: state,
                    mimes: mimes,
                    count: count,
                    list: list
                )
            },
            confirm_read_clipboard_cb: { userdata, confirm, state, request in
                GhosttyRuntime.confirmReadClipboard(userdata: userdata, confirm: confirm, state: state, request: request)
            },
            write_clipboard_cb: { userdata, location, content, count, confirm in
                GhosttyRuntime.writeClipboard(
                    userdata: userdata,
                    location: location,
                    content: content,
                    count: count,
                    confirm: confirm
                )
            },
            close_surface_cb: { userdata, processAlive in
                GhosttyRuntime.closeSurface(userdata: userdata, processAlive: processAlive)
            }
        )
    }

    nonisolated private enum Event: Sendable {
        case mouseShape(surface: UInt, shape: UInt32)
        case mouseVisibility(visible: Bool)
        case openURL(String, surface: UInt?)
        case reloadConfig(soft: Bool, surface: UInt?)
        case configChange(background: TerminalColor?, isApp: Bool)
        case close(surface: UInt, processAlive: Bool)
        case progress(surface: UInt, busy: Bool)
    }

    nonisolated private static func deliver(_ event: Event) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { current?.handle(event) }
        } else {
            DispatchQueue.main.async {
                MainActor.assumeIsolated { current?.handle(event) }
            }
        }
    }

    nonisolated private static func wakeup() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { current?.tick() }
        }
    }

    nonisolated private static func surfaceKey(_ target: ghostty_target_s) -> UInt? {
        guard target.tag == GHOSTTY_TARGET_SURFACE, let surface = target.target.surface else { return nil }
        guard let userdata = ghostty_surface_userdata(surface) else { return nil }
        return UInt(bitPattern: userdata)
    }

    nonisolated private static func action(target: ghostty_target_s, action: ghostty_action_s) -> Bool {
        let key = surfaceKey(target)
        let event: Event?
        switch action.tag {
        case GHOSTTY_ACTION_MOUSE_SHAPE:
            guard let key else { return false }
            event = .mouseShape(surface: key, shape: action.action.mouse_shape.rawValue)
        case GHOSTTY_ACTION_MOUSE_VISIBILITY:
            event = .mouseVisibility(visible: action.action.mouse_visibility == GHOSTTY_MOUSE_VISIBLE)
        case GHOSTTY_ACTION_OPEN_URL:
            let value = action.action.open_url
            guard let url = value.url else { return false }
            let data = Data(bytes: url, count: Int(value.len))
            event = .openURL(String(decoding: data, as: UTF8.self), surface: key)
        case GHOSTTY_ACTION_RELOAD_CONFIG:
            event = .reloadConfig(soft: action.action.reload_config.soft, surface: key)
        case GHOSTTY_ACTION_PROGRESS_REPORT:
            guard let key else { return false }
            event = .progress(surface: key, busy: action.action.progress_report.state != GHOSTTY_PROGRESS_STATE_REMOVE)
        case GHOSTTY_ACTION_CONFIG_CHANGE:
            guard let config = action.action.config_change.config else { return false }
            event = .configChange(background: backgroundColor(of: config), isApp: target.tag == GHOSTTY_TARGET_APP)
        default:
            event = nil
        }
        guard let event else { return false }
        deliver(event)
        return true
    }

    nonisolated private static func closeSurface(userdata: UnsafeMutableRawPointer?, processAlive: Bool) {
        guard let userdata else { return }
        let key = UInt(bitPattern: userdata)
        DispatchQueue.main.async {
            MainActor.assumeIsolated { current?.handle(.close(surface: key, processAlive: processAlive)) }
        }
    }

    private func handle(_ event: Event) {
        switch event {
        case .mouseShape(let key, let shape):
            surfaces[key]?.setCursorShape(ghostty_action_mouse_shape_e(shape))
        case .mouseVisibility(let visible):
            NSCursor.setHiddenUntilMouseMoves(!visible)
        case .openURL(let text, let key):
            onOpenURL?(text, key)
        case .reloadConfig(let soft, let key):
            if soft {
                softReload(surfaceKey: key)
            } else {
                reloadConfig()
            }
        case .configChange(let color, let isApp):
            guard isApp, let color, color != background else { return }
            background = color
            onBackgroundChange?(color)
        case .close(let key, let processAlive):
            surfaces[key]?.surfaceDidClose(processAlive: processAlive)
        case .progress(let key, let busy):
            surfaces[key]?.progressDidChange(busy: busy)
        }
    }

    nonisolated private static func pasteboard(_ location: ghostty_clipboard_e) -> NSPasteboard? {
        switch location {
        case GHOSTTY_CLIPBOARD_STANDARD: .general
        case GHOSTTY_CLIPBOARD_SELECTION: NSPasteboard(name: .init("dev.tim3.selection"))
        default: nil
        }
    }

    nonisolated private static func pasteboardData(_ pasteboard: NSPasteboard, mime: String) -> Data? {
        if mime == "text/plain" {
            let strings = (pasteboard.pasteboardItems ?? []).compactMap { item -> String? in
                if let plist = item.propertyList(forType: .fileURL),
                   let url = NSURL(pasteboardPropertyList: plist, ofType: .fileURL) as URL?,
                   url.isFileURL {
                    return ShellEscape.escape(url.path)
                }
                return item.string(forType: .string)
            }
            guard !strings.isEmpty else { return nil }
            return Data(strings.joined(separator: " ").utf8)
        }
        guard let identifier = UTType(mimeType: mime)?.identifier else { return nil }
        return pasteboard.data(forType: NSPasteboard.PasteboardType(identifier))
    }

    nonisolated private static func availableMimes(_ pasteboard: NSPasteboard) -> [String] {
        var result: [String] = []
        for type in pasteboard.types ?? [] {
            guard var mime = UTType(type.rawValue)?.preferredMIMEType else { continue }
            if mime == "text/plain;charset=utf-8" { mime = "text/plain" }
            if !result.contains(mime) { result.append(mime) }
        }
        if (pasteboard.types ?? []).contains(.fileURL), !result.contains("text/plain") {
            result.insert("text/plain", at: 0)
        }
        return result
    }

    nonisolated private static func readClipboard(
        userdata: UnsafeMutableRawPointer?,
        location: ghostty_clipboard_e,
        state: UnsafeMutableRawPointer?,
        mimes: UnsafePointer<UnsafePointer<CChar>?>?,
        count: Int,
        list: Bool
    ) -> ghostty_clipboard_read_result_e {
        guard Thread.isMainThread, let userdata, let pasteboard = pasteboard(location) else {
            return GHOSTTY_CLIPBOARD_READ_UNSUPPORTED
        }
        let key = UInt(bitPattern: userdata)
        var contents: [(String, Data)] = []
        if let mimes {
            for index in 0..<count {
                guard let pointer = mimes[index] else { continue }
                let mime = String(cString: pointer)
                guard !contents.contains(where: { $0.0 == mime }), let data = pasteboardData(pasteboard, mime: mime) else {
                    continue
                }
                contents.append((mime, data))
            }
        }
        let available = list ? availableMimes(pasteboard) : []
        if contents.isEmpty && !list { return GHOSTTY_CLIPBOARD_READ_UNAVAILABLE }

        let stateKey = UInt(bitPattern: state)
        let completed = MainActor.assumeIsolated { () -> Bool in
            guard let surface = current?.surfaces[key]?.surface else { return false }
            let state = UnsafeMutableRawPointer(bitPattern: stateKey)
            complete(surface: surface, contents: contents, available: available, confirmed: false, state: state)
            return true
        }
        return completed ? GHOSTTY_CLIPBOARD_READ_STARTED : GHOSTTY_CLIPBOARD_READ_UNSUPPORTED
    }

    nonisolated private static func confirmReadClipboard(
        userdata: UnsafeMutableRawPointer?,
        confirm: UnsafePointer<ghostty_clipboard_confirm_s>?,
        state: UnsafeMutableRawPointer?,
        request: ghostty_clipboard_request_e
    ) {
        guard Thread.isMainThread, let userdata else { return }
        let key = UInt(bitPattern: userdata)
        var contents: [(String, Data)] = []
        var available: [String] = []
        if let confirm = confirm?.pointee {
            for index in 0..<confirm.contents_len {
                let item = confirm.contents[index]
                guard let mime = item.mime, let data = item.data else { continue }
                contents.append((String(cString: mime), Data(bytes: data, count: item.len)))
            }
            for index in 0..<confirm.available_len {
                if let mime = confirm.available[index] { available.append(String(cString: mime)) }
            }
        }
        let stateKey = UInt(bitPattern: state)
        let isPaste = request == GHOSTTY_CLIPBOARD_REQUEST_PASTE

        MainActor.assumeIsolated {
            guard let view = current?.surfaces[key] else { return }
            guard isPaste else {
                ghostty_surface_deny_clipboard_request(view.surface, UnsafeMutableRawPointer(bitPattern: stateKey))
                return
            }
            let text = contents.first { $0.0 == "text/plain" }.map { String(decoding: $0.1, as: UTF8.self) } ?? ""
            view.confirmPaste(text) { allowed in
                guard let surface = current?.surfaces[key]?.surface else { return }
                let state = UnsafeMutableRawPointer(bitPattern: stateKey)
                if allowed {
                    complete(surface: surface, contents: contents, available: available, confirmed: true, state: state)
                } else {
                    ghostty_surface_deny_clipboard_request(surface, state)
                }
            }
        }
    }

    nonisolated private static func complete(
        surface: ghostty_surface_t,
        contents: [(String, Data)],
        available: [String],
        confirmed: Bool,
        state: UnsafeMutableRawPointer?
    ) {
        var allocations: [UnsafeMutablePointer<CChar>] = []
        defer { allocations.forEach { free($0) } }
        var items: [ghostty_clipboard_content_s] = []
        for (mime, data) in contents {
            guard let mimePointer = strdup(mime), let buffer = malloc(max(data.count, 1)) else { continue }
            allocations.append(mimePointer)
            let bytes = buffer.assumingMemoryBound(to: CChar.self)
            allocations.append(bytes)
            data.withUnsafeBytes { source in
                if let base = source.baseAddress { buffer.copyMemory(from: base, byteCount: data.count) }
            }
            items.append(ghostty_clipboard_content_s(mime: UnsafePointer(mimePointer), data: UnsafePointer(bytes), len: data.count))
        }
        var availablePointers: [UnsafePointer<CChar>?] = []
        for mime in available {
            guard let pointer = strdup(mime) else { continue }
            allocations.append(pointer)
            availablePointers.append(UnsafePointer(pointer))
        }
        items.withUnsafeBufferPointer { itemsBuffer in
            availablePointers.withUnsafeBufferPointer { availableBuffer in
                var completion = ghostty_clipboard_complete_s(
                    contents: itemsBuffer.baseAddress,
                    contents_len: itemsBuffer.count,
                    available: availableBuffer.baseAddress,
                    available_len: availableBuffer.count,
                    confirmed: confirmed,
                    remember: false
                )
                ghostty_surface_complete_clipboard_request(surface, &completion, state)
            }
        }
    }

    nonisolated private static func writeClipboard(
        userdata: UnsafeMutableRawPointer?,
        location: ghostty_clipboard_e,
        content: UnsafePointer<ghostty_clipboard_content_s>?,
        count: Int,
        confirm: Bool
    ) {
        guard let content, count > 0, let pasteboard = pasteboard(location) else { return }
        var items: [(NSPasteboard.PasteboardType, Data)] = []
        for index in 0..<count {
            let item = content[index]
            guard let mime = item.mime, let data = item.data else { continue }
            let mimeString = String(cString: mime)
            let type: NSPasteboard.PasteboardType
            if mimeString == "text/plain" {
                type = .string
            } else if let identifier = UTType(mimeType: mimeString)?.identifier {
                type = NSPasteboard.PasteboardType(identifier)
            } else {
                continue
            }
            items.append((type, Data(bytes: data, count: item.len)))
        }
        guard !items.isEmpty else { return }
        let write = {
            pasteboard.declareTypes(items.map(\.0), owner: nil)
            for (type, data) in items { pasteboard.setData(data, forType: type) }
        }
        guard confirm else {
            write()
            return
        }
        guard Thread.isMainThread, let userdata else { return }
        let key = UInt(bitPattern: userdata)
        let text = items.first { $0.0 == .string }.map { String(decoding: $0.1, as: UTF8.self) } ?? ""
        MainActor.assumeIsolated {
            current?.surfaces[key]?.confirmClipboardWrite(text) { allowed in
                if allowed { write() }
            }
        }
    }
}

nonisolated enum ShellEscape {
    static func escape(_ path: String) -> String {
        let special = Set("\\ ()[]{}<>\"'`!#$&;|*?\t")
        return path.reduce(into: "") { result, character in
            if special.contains(character) { result.append("\\") }
            result.append(character)
        }
    }
}
