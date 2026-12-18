import Foundation

/// File-backed store for switcher screenshots kept across launches. The shell
/// owns the directory; saved screenshots are the shell's own data, not website
/// data. The setting 「重启后保留切换器截图」 controls whether anything is written
/// here; this store exposes the cleanup side used by settings.
public final class SwitcherScreenshotStore {
    public let directory: URL

    private let fileManager: FileManager

    public init(directory: URL, fileManager: FileManager = .default) {
        self.directory = directory
        self.fileManager = fileManager
    }

    /// Number of saved screenshot files currently on disk.
    public var savedCount: Int {
        savedFileURLs.count
    }

    /// Delete every saved screenshot file. Harmless when the directory does
    /// not exist or is already empty.
    public func clear() {
        for url in savedFileURLs {
            try? fileManager.removeItem(at: url)
        }
    }

    /// Save a screenshot for an instance, overwriting any previous one.
    public func save(_ data: Data, for instanceID: UUID) {
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: fileURL(for: instanceID), options: .atomic)
        } catch {
            // A failed write leaves no saved screenshot; the card still shows
            // its in-memory preview or text fallback.
        }
    }

    /// Load the saved screenshot for an instance, or nil when none exists.
    public func load(for instanceID: UUID) -> Data? {
        try? Data(contentsOf: fileURL(for: instanceID))
    }

    /// Delete the saved screenshot for an instance. Harmless when none exists.
    public func delete(for instanceID: UUID) {
        try? fileManager.removeItem(at: fileURL(for: instanceID))
    }

    /// Saved screenshots are written as JPEG bytes by the App layer; the store
    /// treats the payload as opaque data.
    private static let fileNameExtension = "jpg"

    private func fileURL(for instanceID: UUID) -> URL {
        directory.appendingPathComponent("\(instanceID.uuidString).\(Self.fileNameExtension)")
    }

    private var savedFileURLs: [URL] {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: []
        ) else { return [] }
        return urls.filter { url in
            var isDirectory: ObjCBool = false
            return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory)
                && !isDirectory.boolValue
        }
    }
}

/// Keeps the on-disk switcher screenshots in step with the
/// 「重启后保留切换器截图」 setting: while the setting is off no saved files are
/// kept, and turning it off deletes the saved files immediately.
public final class SwitcherScreenshotRetention {
    private let settings: AppSettings
    private let store: SwitcherScreenshotStore
    private var observerID: UUID?

    public init(settings: AppSettings, store: SwitcherScreenshotStore) {
        self.settings = settings
        self.store = store
        if !settings.keepSwitcherScreenshots {
            store.clear()
        }
        observerID = settings.addKeepSwitcherScreenshotsObserver { [store] enabled in
            guard !enabled else { return }
            store.clear()
        }
    }

    deinit {
        if let observerID {
            settings.removeKeepSwitcherScreenshotsObserver(observerID)
        }
    }
}
