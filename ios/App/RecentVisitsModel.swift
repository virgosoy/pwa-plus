import Combine
import Foundation
import ShellCore

/// Bridges the pure `RecentVisits` list into SwiftUI observation.
final class RecentVisitsModel: ObservableObject {
    @Published private(set) var paths: [String]

    private let visits: RecentVisits

    init(visits: RecentVisits = RecentVisits(storage: UserDefaultsRecentVisitsStorage())) {
        self.visits = visits
        paths = visits.paths
    }

    func record(_ path: String) {
        visits.record(path)
        if paths != visits.paths {
            paths = visits.paths
        }
    }

    /// Clear the list. Only touches the shell's own recent visits; website
    /// data is unaffected.
    func removeAll() {
        visits.removeAll()
        if paths != visits.paths {
            paths = visits.paths
        }
    }
}

/// Persists recent visits in `UserDefaults`, which survives app restarts.
final class UserDefaultsRecentVisitsStorage: RecentVisitsStorage {
    private static let key = "recentVisits"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func read() -> [String] {
        defaults.stringArray(forKey: Self.key) ?? []
    }

    func write(_ paths: [String]) {
        defaults.set(paths, forKey: Self.key)
    }
}
