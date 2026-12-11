import XCTest
@testable import ShellCore

final class StorageUsageScannerTests: XCTestCase {
    private var temporaryRoots: [URL] = []

    override func tearDownWithError() throws {
        for root in temporaryRoots {
            try? FileManager.default.removeItem(at: root)
        }
        temporaryRoots = []
    }

    func testSumsFilesInAMappedCategoryDirectory() throws {
        let root = try makeRoot()
        try writeFile("NetworkCache/cache.bin", bytes: 100, in: root)

        let scanner = StorageUsageScanner(
            roots: [root],
            categoryDirectories: ["NetworkCache": .httpCache]
        )

        let usage = try scanner.scan()

        XCTAssertEqual(usage.source, .directoryScan)
        XCTAssertEqual(usage.totalBytes, 100)
        XCTAssertEqual(usage.bytes(for: .httpCache), 100)
        XCTAssertEqual(usage.bytes(for: .offlineData), 0)
        XCTAssertEqual(usage.bytes(for: .localData), 0)
        XCTAssertEqual(usage.bytes(for: .other), 0)
    }

    func testSumsMultipleRootsAndMapsUnknownFilesToOther() throws {
        let cachesRoot = try makeRoot()
        let websiteRoot = try makeRoot()
        try writeFile("NetworkCache/http.bin", bytes: 100, in: cachesRoot)
        try writeFile("CacheStorage/offline.bin", bytes: 200, in: cachesRoot)
        try writeFile("ServiceWorkers/sw.bin", bytes: 30, in: cachesRoot)
        try writeFile("misc.bin", bytes: 7, in: cachesRoot)
        try writeFile("LocalStorage/local.bin", bytes: 300, in: websiteRoot)
        try writeFile("Cookies.bin", bytes: 9, in: websiteRoot)

        let scanner = StorageUsageScanner(
            roots: [cachesRoot, websiteRoot],
            categoryDirectories: [
                "NetworkCache": .httpCache,
                "CacheStorage": .offlineData,
                "ServiceWorkers": .offlineData,
                "LocalStorage": .localData
            ]
        )

        let usage = try scanner.scan()

        XCTAssertEqual(usage.totalBytes, 646)
        XCTAssertEqual(usage.bytes(for: .httpCache), 100)
        XCTAssertEqual(usage.bytes(for: .offlineData), 230)
        XCTAssertEqual(usage.bytes(for: .localData), 300)
        XCTAssertEqual(usage.bytes(for: .other), 16)
    }

    func testMapsMultiSegmentCategoryDirectories() throws {
        let root = try makeRoot()
        try writeFile("WebKit/WebsiteData/LocalStorage/data.bin", bytes: 120, in: root)
        try writeFile("WebKit/WebsiteData/LocalStorageExtra/ignored.bin", bytes: 10, in: root)
        try writeFile("WebKit/WebsiteData/Cookies.bin", bytes: 30, in: root)

        let scanner = StorageUsageScanner(
            roots: [root],
            categoryDirectories: ["WebKit/WebsiteData/LocalStorage": .localData]
        )

        let usage = try scanner.scan()

        XCTAssertEqual(usage.totalBytes, 160)
        XCTAssertEqual(usage.bytes(for: .localData), 120)
        XCTAssertEqual(usage.bytes(for: .other), 40)
    }

    func testMissingRootsAndCategoryDirectoriesContributeZero() throws {
        let root = try makeRoot()
        try writeFile("NetworkCache/cache.bin", bytes: 100, in: root)
        let missingRoot = root.appendingPathComponent("does-not-exist")

        let scanner = StorageUsageScanner(
            roots: [root, missingRoot],
            categoryDirectories: [
                "NetworkCache": .httpCache,
                "LocalStorage": .localData
            ]
        )

        let usage = try scanner.scan()

        XCTAssertEqual(usage.totalBytes, 100)
        XCTAssertEqual(usage.bytes(for: .httpCache), 100)
        XCTAssertEqual(usage.bytes(for: .localData), 0)
    }

    func testUnreadableRootFailsTheScan() throws {
        let root = try makeRoot()
        let notADirectory = root.appendingPathComponent("file-not-dir")
        try Data([0]).write(to: notADirectory)

        let scanner = StorageUsageScanner(roots: [notADirectory], categoryDirectories: [:])

        XCTAssertThrowsError(try scanner.scan()) { error in
            XCTAssertEqual(error as? StorageScanError, .rootUnreadable(notADirectory))
        }
    }

    func testSymbolicLinksAreNotCounted() throws {
        let root = try makeRoot()
        try writeFile("NetworkCache/cache.bin", bytes: 100, in: root)
        let link = root.appendingPathComponent("NetworkCache/link.bin")
        do {
            try FileManager.default.createSymbolicLink(
                at: link,
                withDestinationURL: root.appendingPathComponent("NetworkCache/cache.bin")
            )
        } catch {
            throw XCTSkip("Symbolic links are unavailable on this machine: \(error)")
        }

        let scanner = StorageUsageScanner(
            roots: [root],
            categoryDirectories: ["NetworkCache": .httpCache]
        )

        let usage = try scanner.scan()

        XCTAssertEqual(usage.totalBytes, 100)
        XCTAssertEqual(usage.bytes(for: .httpCache), 100)
    }

    // MARK: - Helpers

    private func makeRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShellCoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        temporaryRoots.append(root)
        return root
    }

    private func writeFile(_ relativePath: String, bytes: Int, in root: URL) throws {
        let file = root.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(repeating: 0xAB, count: bytes).write(to: file)
    }
}
