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
    private var retainedInstanceCountObservers = ObserverRegistry<Int>()
    private var keepSwitcherScreenshotsObservers = ObserverRegistry<Bool>()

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
        retainedInstanceCountObservers.add(observer)
    }

    public func removeRetainedInstanceCountObserver(_ id: UUID) {
        retainedInstanceCountObservers.remove(id)
    }

    /// Register an observer called after the 「重启后保留切换器截图」 setting changes.
    /// Returns a token to pass to `removeKeepSwitcherScreenshotsObserver`.
    @discardableResult
    public func addKeepSwitcherScreenshotsObserver(
        _ observer: @escaping (Bool) -> Void
    ) -> UUID {
        keepSwitcherScreenshotsObservers.add(observer)
    }

    public func removeKeepSwitcherScreenshotsObserver(_ id: UUID) {
        keepSwitcherScreenshotsObservers.remove(id)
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
                retainedInstanceCountObservers.notify(clamped)
            }
        }
    }

    public var keepSwitcherScreenshots: Bool {
        get { values.keepSwitcherScreenshots }
        set {
            let changed = newValue != values.keepSwitcherScreenshots
            values.keepSwitcherScreenshots = newValue
            storage.write(values)
            if changed {
                keepSwitcherScreenshotsObservers.notify(newValue)
            }
        }
    }

    private static func clamp(_ count: Int) -> Int {
        min(max(count, minimumRetainedInstanceCount), maximumRetainedInstanceCount)
    }
}

/// Small observer registry shared by the settings change notifications.
private struct ObserverRegistry<Value> {
    private var observers: [UUID: (Value) -> Void] = [:]

    @discardableResult
    mutating func add(_ observer: @escaping (Value) -> Void) -> UUID {
        let id = UUID()
        observers[id] = observer
        return id
    }

    mutating func remove(_ id: UUID) {
        observers.removeValue(forKey: id)
    }

    func notify(_ value: Value) {
        for observer in observers.values {
            observer(value)
        }
    }
}
