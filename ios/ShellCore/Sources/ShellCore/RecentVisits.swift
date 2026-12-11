import Foundation

/// Where recent visits are persisted. Injected so the logic stays pure and
/// testable without touching `UserDefaults`.
public protocol RecentVisitsStorage {
    func read() -> [String]
    func write(_ paths: [String])
}

/// The persisted list of recently loaded sub-app paths, most recent first.
public final class RecentVisits {
    public private(set) var paths: [String]
    private let storage: RecentVisitsStorage

    public init(storage: RecentVisitsStorage) {
        self.storage = storage
        paths = storage.read()
    }

    /// Record a successfully loaded relative path. Recording an existing path
    /// moves it to the front instead of duplicating it.
    public func record(_ path: String) {
        paths.removeAll { $0 == path }
        paths.insert(path, at: 0)
        storage.write(paths)
    }

    /// Clear the list and persist the empty result.
    public func removeAll() {
        paths.removeAll()
        storage.write(paths)
    }
}
