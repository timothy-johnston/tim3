import CoreServices
import Foundation

public final class DirectoryWatcher: @unchecked Sendable {
    public struct Change: Sendable {
        public let paths: [String]
        public let needsRescan: Bool
    }

    private static let rescanFlags = FSEventStreamEventFlags(
        kFSEventStreamEventFlagMustScanSubDirs
            | kFSEventStreamEventFlagUserDropped
            | kFSEventStreamEventFlagKernelDropped
            | kFSEventStreamEventFlagRootChanged
    )

    private let root: String
    private let prefixes: [String]
    private let onChange: @Sendable (Change) -> Void
    private let queue = DispatchQueue(label: "dev.tim3.directory-watcher")
    private var stream: FSEventStreamRef?

    public init(root: URL, subdirectories: [String], onChange: @escaping @Sendable (Change) -> Void) {
        let resolvedRoot = RealPath.resolve(root.path)
        self.root = resolvedRoot
        prefixes = subdirectories.map { resolvedRoot + "/" + $0 }
        self.onChange = onChange
    }

    deinit {
        stop()
    }

    public func start() {
        guard stream == nil else { return }
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagNoDefer
        )
        guard let stream = FSEventStreamCreate(
            nil,
            { _, info, count, paths, eventFlags, _ in
                guard let info else { return }
                let watcher = Unmanaged<DirectoryWatcher>.fromOpaque(info).takeUnretainedValue()
                let list = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
                let flags = (0..<count).map { eventFlags[$0] }
                watcher.handle(paths: Array(list.prefix(count)), flags: flags)
            },
            &context,
            [root] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.25,
            flags
        ) else { return }
        FSEventStreamSetDispatchQueue(stream, queue)
        FSEventStreamStart(stream)
        self.stream = stream
    }

    public func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    private func handle(paths: [String], flags: [FSEventStreamEventFlags]) {
        let needsRescan = flags.contains { $0 & Self.rescanFlags != 0 }
        let relevant = paths.filter { path in
            prefixes.contains { path == $0 || path.hasPrefix($0 + "/") }
        }
        guard needsRescan || !relevant.isEmpty else { return }
        onChange(Change(paths: relevant, needsRescan: needsRescan))
    }
}
