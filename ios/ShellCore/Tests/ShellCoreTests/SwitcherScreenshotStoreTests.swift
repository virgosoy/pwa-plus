import Foundation
import XCTest
@testable import ShellCore

final class SwitcherScreenshotStoreTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SwitcherScreenshotStoreTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func createSavedScreenshot(_ name: String = "\(UUID().uuidString).jpg") throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data([0xFF, 0xD8, 0xFF]).write(to: directory.appendingPathComponent(name))
    }

    func testStoreWithoutSavedFilesReportsZero() {
        let store = SwitcherScreenshotStore(directory: directory)

        XCTAssertEqual(store.savedCount, 0)
    }

    func testCountsSavedScreenshotFiles() throws {
        try createSavedScreenshot("a.jpg")
        try createSavedScreenshot("b.jpg")
        let store = SwitcherScreenshotStore(directory: directory)

        XCTAssertEqual(store.savedCount, 2)
    }

    func testClearDeletesSavedFilesAndReportsZero() throws {
        try createSavedScreenshot("a.jpg")
        try createSavedScreenshot("b.jpg")
        let store = SwitcherScreenshotStore(directory: directory)

        store.clear()

        XCTAssertEqual(store.savedCount, 0)
        let remaining = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertTrue(remaining.isEmpty)
    }

    func testRetentionClearsSavedFilesWhenSettingStartsOff() throws {
        try createSavedScreenshot("a.jpg")
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        let store = SwitcherScreenshotStore(directory: directory)
        let retention = SwitcherScreenshotRetention(settings: settings, store: store)

        withExtendedLifetime(retention) {
            XCTAssertEqual(store.savedCount, 0)
        }
    }

    func testRetentionKeepsSavedFilesWhileSettingOnAndClearsWhenTurnedOff() throws {
        try createSavedScreenshot("a.jpg")
        let settings = AppSettings(
            storage: InMemoryAppSettingsStorage(
                AppSettingsValues(
                    restoreInputFocus: true,
                    retainedInstanceCount: 4,
                    keepSwitcherScreenshots: true
                )
            )
        )
        let store = SwitcherScreenshotStore(directory: directory)
        let retention = SwitcherScreenshotRetention(settings: settings, store: store)

        withExtendedLifetime(retention) {
            XCTAssertEqual(store.savedCount, 1)

            settings.keepSwitcherScreenshots = true
            XCTAssertEqual(store.savedCount, 1)

            settings.keepSwitcherScreenshots = false
            XCTAssertEqual(store.savedCount, 0)
            XCTAssertEqual(settings.keepSwitcherScreenshots, false)
        }
    }

    func testClearOnMissingDirectoryIsHarmless() {
        let store = SwitcherScreenshotStore(directory: directory)

        store.clear()

        XCTAssertEqual(store.savedCount, 0)
    }
}
