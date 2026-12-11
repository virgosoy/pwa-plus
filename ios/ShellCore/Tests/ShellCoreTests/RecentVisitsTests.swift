import XCTest
@testable import ShellCore

final class RecentVisitsTests: XCTestCase {
    func testRecordsLoadedPath() {
        let visits = RecentVisits(storage: InMemoryRecentVisitsStorage())

        visits.record("/pwa-plus/a/")

        XCTAssertEqual(visits.paths, ["/pwa-plus/a/"])
    }

    func testRecordingExistingPathMovesItToTheFrontWithoutDuplicating() {
        let visits = RecentVisits(storage: InMemoryRecentVisitsStorage())

        visits.record("/pwa-plus/a/")
        visits.record("/pwa-plus/b/")
        visits.record("/pwa-plus/a/")

        XCTAssertEqual(visits.paths, ["/pwa-plus/a/", "/pwa-plus/b/"])
    }

    func testPersistsAcrossStoreInstances() {
        let storage = InMemoryRecentVisitsStorage()
        RecentVisits(storage: storage).record("/pwa-plus/a/")

        let reloaded = RecentVisits(storage: storage)

        XCTAssertEqual(reloaded.paths, ["/pwa-plus/a/"])
    }

    func testRemoveAllClearsTheListAndPersists() {
        let storage = InMemoryRecentVisitsStorage()
        let visits = RecentVisits(storage: storage)
        visits.record("/pwa-plus/a/")
        visits.record("/pwa-plus/b/")

        visits.removeAll()

        XCTAssertEqual(visits.paths, [])
        XCTAssertEqual(RecentVisits(storage: storage).paths, [])
    }
}

private final class InMemoryRecentVisitsStorage: RecentVisitsStorage {
    private(set) var saved: [String]

    init(_ saved: [String] = []) {
        self.saved = saved
    }

    func read() -> [String] { saved }

    func write(_ paths: [String]) { saved = paths }
}
