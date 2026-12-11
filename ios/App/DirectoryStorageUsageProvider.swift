import Foundation
import ShellCore

/// Measures the website-data directories in the app sandbox.
///
/// Unlike the WebKit SPI this only uses public file APIs, so both builds
/// enable it. Paths mirror WebKit's on-disk layout (not documented by Apple).
struct DirectoryStorageUsageProvider: StorageUsageProviding {
    private let scanner: StorageUsageScanner

    init(fileManager: FileManager = .default) {
        let library = fileManager.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        scanner = StorageUsageScanner(
            roots: [
                library
                    .appendingPathComponent("WebKit", isDirectory: true)
                    .appendingPathComponent("WebsiteData", isDirectory: true),
                caches.appendingPathComponent("WebKit", isDirectory: true),
            ],
            categoryDirectories: [
                // Keys are paths relative to a root; the scanner applies
                // every key to both roots.
                // Library/WebKit/WebsiteData
                "LocalStorage": .localData,
                "IndexedDB": .localData,
                "WebSQL": .localData,
                "FileSystem": .localData,
                // Library/Caches/WebKit
                "NetworkCache": .httpCache,
                "CacheStorage": .offlineData,
                "ServiceWorkers": .offlineData,
                "OfflineWebApplicationCache": .offlineData,
            ]
        )
    }

    func measure() async throws -> StorageUsage {
        try scanner.scan()
    }
}
