import Combine
import Foundation
import ShellCore

/// Observable wrapper around the pure `AppSettings` model for SwiftUI. It also
/// owns the on-disk switcher screenshot store and keeps it in step with the
/// 「重启后保留切换器截图」 setting.
final class AppSettingsModel: ObservableObject {
    let settings: AppSettings
    let screenshotStore: SwitcherScreenshotStore

    @Published private(set) var restoreInputFocus: Bool
    @Published private(set) var retainedInstanceCount: Int
    @Published private(set) var keepSwitcherScreenshots: Bool
    @Published private(set) var savedScreenshotCount: Int

    /// Called after saved screenshot files were cleared (setting turned off
    /// or manual cleanup), so memory previews loaded from disk are dropped.
    var onSavedScreenshotsCleared: (() -> Void)?

    /// Retained for the model's lifetime: it deletes saved screenshots when
    /// the retention setting is off, including when it is turned off.
    private let screenshotRetention: SwitcherScreenshotRetention

    init(
        settingsStorage: AppSettingsStorage = UserDefaultsAppSettingsStorage(),
        screenshotStore: SwitcherScreenshotStore = .appDefault()
    ) {
        let settings = AppSettings(storage: settingsStorage)
        self.settings = settings
        self.screenshotStore = screenshotStore
        screenshotRetention = SwitcherScreenshotRetention(settings: settings, store: screenshotStore)
        _restoreInputFocus = Published(initialValue: settings.restoreInputFocus)
        _retainedInstanceCount = Published(initialValue: settings.retainedInstanceCount)
        _keepSwitcherScreenshots = Published(initialValue: settings.keepSwitcherScreenshots)
        _savedScreenshotCount = Published(initialValue: screenshotStore.savedCount)
    }

    func setRestoreInputFocus(_ enabled: Bool) {
        settings.restoreInputFocus = enabled
        restoreInputFocus = settings.restoreInputFocus
    }

    func setRetainedInstanceCount(_ count: Int) {
        settings.retainedInstanceCount = count
        retainedInstanceCount = settings.retainedInstanceCount
    }

    func setKeepSwitcherScreenshots(_ enabled: Bool) {
        settings.keepSwitcherScreenshots = enabled
        keepSwitcherScreenshots = settings.keepSwitcherScreenshots
        savedScreenshotCount = screenshotStore.savedCount
        if !enabled {
            onSavedScreenshotsCleared?()
        }
    }

    func clearSwitcherScreenshots() {
        screenshotStore.clear()
        savedScreenshotCount = screenshotStore.savedCount
        onSavedScreenshotsCleared?()
    }

    func refreshSavedScreenshotCount() {
        savedScreenshotCount = screenshotStore.savedCount
    }
}
