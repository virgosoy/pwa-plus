import XCTest
@testable import ShellCore

final class StorageReportServiceTests: XCTestCase {
    private let webKitUsage = StorageUsage(
        source: .webKit,
        totalBytes: 1_000,
        bytesByCategory: [.httpCache: 400, .offlineData: 300, .localData: 200, .other: 100]
    )
    private let scanUsage = StorageUsage(
        source: .directoryScan,
        totalBytes: 900,
        bytesByCategory: [.httpCache: 350, .offlineData: 250, .localData: 250, .other: 50]
    )

    func testMeasuresEveryEnabledSource() async {
        let service = StorageReportService(providers: [
            .webKit: FakeStorageUsageProvider(succeedingWith: webKitUsage),
            .directoryScan: FakeStorageUsageProvider(succeedingWith: scanUsage)
        ])

        let report = await service.measure()

        XCTAssertEqual(report.enabledSources, [.webKit, .directoryScan])
        XCTAssertEqual(report.measurement(for: .webKit), .usage(webKitUsage))
        XCTAssertEqual(report.measurement(for: .directoryScan), .usage(scanUsage))
        XCTAssertEqual(report.usage(for: .webKit), webKitUsage)
        XCTAssertFalse(report.isEmpty)
    }

    func testOneFailingSourceDoesNotAffectTheOtherOrSubstituteItsNumbers() async {
        let service = StorageReportService(providers: [
            .webKit: FakeStorageUsageProvider(failingWith: FakeStorageError.unavailable),
            .directoryScan: FakeStorageUsageProvider(succeedingWith: scanUsage)
        ])

        let report = await service.measure()

        XCTAssertEqual(report.enabledSources, [.webKit, .directoryScan])
        XCTAssertEqual(report.measurement(for: .webKit), .failed)
        XCTAssertNil(report.usage(for: .webKit))
        XCTAssertEqual(report.measurement(for: .directoryScan), .usage(scanUsage))
        XCTAssertEqual(report.usage(for: .directoryScan), scanUsage)
    }

    func testDirectoryScanFailureDoesNotAffectWebKitNumbers() async {
        let service = StorageReportService(providers: [
            .webKit: FakeStorageUsageProvider(succeedingWith: webKitUsage),
            .directoryScan: FakeStorageUsageProvider(failingWith: FakeStorageError.unavailable)
        ])

        let report = await service.measure()

        XCTAssertEqual(report.measurement(for: .webKit), .usage(webKitUsage))
        XCTAssertEqual(report.measurement(for: .directoryScan), .failed)
        XCTAssertNil(report.usage(for: .directoryScan))
    }

    func testBothSourcesFailingLeavesTheReportEmpty() async {
        let service = StorageReportService(providers: [
            .webKit: FakeStorageUsageProvider(failingWith: FakeStorageError.unavailable),
            .directoryScan: FakeStorageUsageProvider(failingWith: FakeStorageError.unavailable)
        ])

        let report = await service.measure()

        XCTAssertTrue(report.isEmpty)
        XCTAssertEqual(report.usages, [:])
        XCTAssertEqual(report.measurement(for: .webKit), .failed)
        XCTAssertEqual(report.measurement(for: .directoryScan), .failed)
    }

    func testOnlyTheInjectedSourceAppearsInTheReport() async {
        let service = StorageReportService(providers: [
            .directoryScan: FakeStorageUsageProvider(succeedingWith: scanUsage)
        ])

        let report = await service.measure()

        XCTAssertEqual(report.enabledSources, [.directoryScan])
        XCTAssertEqual(report.usages, [.directoryScan: scanUsage])
        XCTAssertNil(report.measurement(for: .webKit))
    }
}

private enum FakeStorageError: Error {
    case unavailable
}

private struct FakeStorageUsageProvider: StorageUsageProviding {
    private let result: Result<StorageUsage, FakeStorageError>

    init(succeedingWith usage: StorageUsage) {
        result = .success(usage)
    }

    init(failingWith error: FakeStorageError) {
        result = .failure(error)
    }

    func measure() async throws -> StorageUsage {
        try result.get()
    }
}
