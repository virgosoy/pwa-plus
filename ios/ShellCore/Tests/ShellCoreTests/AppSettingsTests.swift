import XCTest
@testable import ShellCore

final class AppSettingsTests: XCTestCase {
    func testDefaults() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())

        XCTAssertTrue(settings.restoreInputFocus)
        XCTAssertEqual(settings.retainedInstanceCount, 4)
        XCTAssertFalse(settings.keepSwitcherScreenshots)
    }

    func testRetainedInstanceCountIsClampedToRange() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())

        settings.retainedInstanceCount = 0
        XCTAssertEqual(settings.retainedInstanceCount, 1)

        settings.retainedInstanceCount = 7
        XCTAssertEqual(settings.retainedInstanceCount, 6)

        settings.retainedInstanceCount = 3
        XCTAssertEqual(settings.retainedInstanceCount, 3)
    }

    func testStoredOutOfRangeCountIsClampedOnLoad() {
        let storage = InMemoryAppSettingsStorage(
            AppSettingsValues(
                restoreInputFocus: true,
                retainedInstanceCount: 9,
                keepSwitcherScreenshots: false
            )
        )

        let settings = AppSettings(storage: storage)

        XCTAssertEqual(settings.retainedInstanceCount, 6)
        XCTAssertEqual(storage.saved?.retainedInstanceCount, 6)
    }

    func testNotifiesAllRetainedInstanceCountObserversUntilRemoved() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        var first: [Int] = []
        var second: [Int] = []
        let firstID = settings.addRetainedInstanceCountObserver { first.append($0) }
        settings.addRetainedInstanceCountObserver { second.append($0) }

        settings.retainedInstanceCount = 2
        settings.removeRetainedInstanceCountObserver(firstID)
        settings.retainedInstanceCount = 3

        XCTAssertEqual(first, [2])
        XCTAssertEqual(second, [2, 3])
    }

    func testNotifiesAllKeepSwitcherScreenshotsObserversUntilRemoved() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        var first: [Bool] = []
        var second: [Bool] = []
        let firstID = settings.addKeepSwitcherScreenshotsObserver { first.append($0) }
        settings.addKeepSwitcherScreenshotsObserver { second.append($0) }

        settings.keepSwitcherScreenshots = true
        settings.removeKeepSwitcherScreenshotsObserver(firstID)
        settings.keepSwitcherScreenshots = false
        settings.keepSwitcherScreenshots = false

        XCTAssertEqual(first, [true])
        XCTAssertEqual(second, [true, false])
    }

    func testPersistsAcrossInstances() {
        let storage = InMemoryAppSettingsStorage()
        let settings = AppSettings(storage: storage)

        settings.restoreInputFocus = false
        settings.retainedInstanceCount = 2
        settings.keepSwitcherScreenshots = true

        let reloaded = AppSettings(storage: storage)
        XCTAssertFalse(reloaded.restoreInputFocus)
        XCTAssertEqual(reloaded.retainedInstanceCount, 2)
        XCTAssertTrue(reloaded.keepSwitcherScreenshots)
    }
}
