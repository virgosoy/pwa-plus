import Foundation
import ShellCore

extension SwitcherScreenshotStore {
    /// The shell sandbox directory where persisted switcher screenshots live.
    static func appDefault() -> SwitcherScreenshotStore {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        let directory = base
            .appendingPathComponent("SwitcherScreenshots", isDirectory: true)
        return SwitcherScreenshotStore(directory: directory)
    }
}
