import Foundation

/// Persisted values of the shell's app-switcher settings.
public struct AppSettingsValues: Equatable {
    public var restoreInputFocus: Bool
    public var retainedInstanceCount: Int
    public var keepSwitcherScreenshots: Bool

    public static let defaults = AppSettingsValues(
        restoreInputFocus: true,
        retainedInstanceCount: 4,
        keepSwitcherScreenshots: false
    )

    public init(
        restoreInputFocus: Bool,
        retainedInstanceCount: Int,
        keepSwitcherScreenshots: Bool
    ) {
        self.restoreInputFocus = restoreInputFocus
        self.retainedInstanceCount = retainedInstanceCount
        self.keepSwitcherScreenshots = keepSwitcherScreenshots
    }
}

/// Persists settings values. Injected so the model stays free of UserDefaults.
public protocol AppSettingsStorage {
    func read() -> AppSettingsValues?
    func write(_ values: AppSettingsValues)
}

/// App-switcher settings model with defaults and clamping.
public final class AppSettings {
    public static let minimumRetainedInstanceCount = 1
    public static let maximumRetainedInstanceCount = 6

    private let storage: AppSettingsStorage
    private var values: AppSettingsValues
    private var retainedInstanceCountObservers: [UUID: (Int) -> Void] = [:]

    public init(storage: AppSettingsStorage) {
        self.storage = storage
        var values = storage.read() ?? .defaults
        let clamped = Self.clamp(values.retainedInstanceCount)
        if clamped != values.retainedInstanceCount {
            values.retainedInstanceCount = clamped
            storage.write(values)
        }
        self.values = values
    }

    /// Register an observer called after the clamped retention count changes.
    /// Returns a token to pass to `removeRetainedInstanceCountObserver`.
    @discardableResult
    public func addRetainedInstanceCountObserver(
        _ observer: @escaping (Int) -> Void
    ) -> UUID {
        let id = UUID()
        retainedInstanceCountObservers[id] = observer
        return id
    }

    public func removeRetainedInstanceCountObserver(_ id: UUID) {
        retainedInstanceCountObservers.removeValue(forKey: id)
    }

    public var restoreInputFocus: Bool {
        get { values.restoreInputFocus }
        set {
            values.restoreInputFocus = newValue
            storage.write(values)
        }
    }

    public var retainedInstanceCount: Int {
        get { values.retainedInstanceCount }
        set {
            let clamped = Self.clamp(newValue)
            let changed = clamped != values.retainedInstanceCount
            values.retainedInstanceCount = clamped
            storage.write(values)
            if changed {
                for observer in retainedInstanceCountObservers.values {
                    observer(clamped)
                }
            }
        }
    }

    public var keepSwitcherScreenshots: Bool {
        get { values.keepSwitcherScreenshots }
        set {
            values.keepSwitcherScreenshots = newValue
            storage.write(values)
        }
    }

    private static func clamp(_ count: Int) -> Int {
        min(max(count, minimumRetainedInstanceCount), maximumRetainedInstanceCount)
    }
}
