import Combine
import Foundation
import ShellCore

/// App-layer bridge between the pure `InstanceSession` state machine and
/// SwiftUI. Publishes session state, persists it in `UserDefaults`, and
/// exposes the open/switch/close commands. `ShellView` mirrors the resulting
/// current instance onto `InstanceWebViewManager`.
final class InstanceSessionModel: ObservableObject {
    let settingsModel: AppSettingsModel

    var settings: AppSettings {
        settingsModel.settings
    }

    @Published private(set) var cards: [Instance]
    @Published private(set) var currentInstanceID: Instance.ID?
    @Published private(set) var isShowingStartPage: Bool
    @Published private(set) var canSwitchToPreviousApp: Bool

    /// Called when LRU eviction turns a running instance into a placeholder,
    /// so its WebView can be destroyed.
    var onInstanceEvicted: ((Instance.ID) -> Void)?

    private let session: InstanceSession

    init(
        sessionStorage: SessionStorage = UserDefaultsSessionStorage(),
        settingsStorage: AppSettingsStorage = UserDefaultsAppSettingsStorage(),
        screenshotStore: SwitcherScreenshotStore = .appDefault()
    ) {
        let settingsModel = AppSettingsModel(
            settingsStorage: settingsStorage,
            screenshotStore: screenshotStore
        )
        let settings = settingsModel.settings
        let session = InstanceSession(settings: settings, storage: sessionStorage)
        self.settingsModel = settingsModel
        self.session = session
        _cards = Published(initialValue: session.cards)
        _currentInstanceID = Published(initialValue: session.currentInstanceID)
        _isShowingStartPage = Published(initialValue: session.isShowingStartPage)
        _canSwitchToPreviousApp = Published(initialValue: session.previousAppTarget != nil)
        session.onInstanceEvicted = { [weak self] id in
            guard let self else { return }
            self.onInstanceEvicted?(id)
            self.refresh()
        }
    }

    var currentInstance: Instance? {
        session.currentInstance
    }

    func instance(_ id: Instance.ID) -> Instance? {
        session.instance(id)
    }

    /// Address-bar open rule: running instances ask the caller to choose;
    /// otherwise a placeholder is reused or a new instance is created.
    @discardableResult
    func openFromAddressBar(_ path: String) -> AddressBarOpenOutcome {
        let outcome = session.openFromAddressBar(path)
        refresh()
        return outcome
    }

    /// Recent-visit tap rule: switch to a running instance, reuse a
    /// placeholder, or create a new instance.
    @discardableResult
    func openFromRecentVisit(_ path: String) -> Instance {
        let instance = session.openFromRecentVisit(path)
        refresh()
        return instance
    }

    /// Force a new same-path instance (recent-visit long press and the
    /// chooser's 「新建实例」).
    @discardableResult
    func createNewInstance(forPath path: String) -> Instance {
        let instance = session.createNewInstance(forPath: path)
        refresh()
        return instance
    }

    /// Switch to a running instance or reload a placeholder card.
    @discardableResult
    func activate(_ id: Instance.ID) -> Instance? {
        let instance = session.activate(id)
        refresh()
        return instance
    }

    /// Restore the most recently used card as a running instance on launch.
    /// Returns nil when no cards were restored (start page).
    @discardableResult
    func restoreOnLaunch() -> Instance? {
        let instance = session.restoreOnLaunch()
        refresh()
        return instance
    }

    /// In-page load: updates the current instance's last path and title only.
    func recordPageLoad(path: String, title: String?) {
        session.recordPageLoad(path: path, title: title)
        refresh()
    }

    /// Close a card. Closing the current instance moves to the previous
    /// running instance, or the start page when none remain.
    func close(_ id: Instance.ID) {
        session.close(id)
        refresh()
    }

    /// Toggle to the previous app; no-op when fewer than two are running.
    @discardableResult
    func switchToPreviousApp() -> Instance? {
        let instance = session.switchToPreviousApp()
        refresh()
        return instance
    }

    private func refresh() {
        cards = session.cards
        currentInstanceID = session.currentInstanceID
        isShowingStartPage = session.isShowingStartPage
        canSwitchToPreviousApp = session.previousAppTarget != nil
    }
}

/// Persists the session snapshot in `UserDefaults` so unclosed cards survive
/// app restarts as `notOpen` placeholders.
final class UserDefaultsSessionStorage: SessionStorage {
    private static let key = "instanceSession"

    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func read() -> SessionSnapshot? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        return try? decoder.decode(SessionSnapshot.self, from: data)
    }

    func write(_ snapshot: SessionSnapshot) {
        guard let data = try? encoder.encode(snapshot) else { return }
        defaults.set(data, forKey: Self.key)
    }
}

/// Persists the switcher settings values in `UserDefaults`.
final class UserDefaultsAppSettingsStorage: AppSettingsStorage {
    private enum Key {
        static let restoreInputFocus = "switcher.restoreInputFocus"
        static let retainedInstanceCount = "switcher.retainedInstanceCount"
        static let keepSwitcherScreenshots = "switcher.keepSwitcherScreenshots"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func read() -> AppSettingsValues? {
        let focus = boolValue(forKey: Key.restoreInputFocus)
        let retained = intValue(forKey: Key.retainedInstanceCount)
        let screenshots = boolValue(forKey: Key.keepSwitcherScreenshots)
        guard focus != nil || retained != nil || screenshots != nil else { return nil }
        let defaultsValues = AppSettingsValues.defaults
        return AppSettingsValues(
            restoreInputFocus: focus ?? defaultsValues.restoreInputFocus,
            retainedInstanceCount: retained ?? defaultsValues.retainedInstanceCount,
            keepSwitcherScreenshots: screenshots ?? defaultsValues.keepSwitcherScreenshots
        )
    }

    func write(_ values: AppSettingsValues) {
        defaults.set(values.restoreInputFocus, forKey: Key.restoreInputFocus)
        defaults.set(values.retainedInstanceCount, forKey: Key.retainedInstanceCount)
        defaults.set(values.keepSwitcherScreenshots, forKey: Key.keepSwitcherScreenshots)
    }

    private func boolValue(forKey key: String) -> Bool? {
        defaults.object(forKey: key) == nil ? nil : defaults.bool(forKey: key)
    }

    private func intValue(forKey key: String) -> Int? {
        defaults.object(forKey: key) == nil ? nil : defaults.integer(forKey: key)
    }
}
