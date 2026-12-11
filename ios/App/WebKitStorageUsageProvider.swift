#if PWA_STORAGE_SPI
import Foundation
import ShellCore
import WebKit

/// Measures website data through WebKit's private SPI. Only the SPI build
/// compiles this; the public build has no WebKit source at all.
struct WebKitStorageUsageProvider: StorageUsageProviding {
    enum MeasurementError: Error {
        /// The SPI is missing, failed, returned a partial answer, or was
        /// simulated away.
        case measurementUnavailable
    }

    func measure() async throws -> StorageUsage {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-PWAStorageSimulateSPIUnavailable") {
            throw MeasurementError.measurementUnavailable
        }
        #endif

        let measurement: PWAWebsiteDataMeasurement? = await withCheckedContinuation { continuation in
            WebsiteDataSizeReader.fetchWebsiteDataSize { measurement in
                continuation.resume(returning: measurement)
            }
        }
        guard let measurement else {
            throw MeasurementError.measurementUnavailable
        }

        let httpCache = bytes(in: measurement, for: Self.httpCacheTypes)
        let offlineData = bytes(in: measurement, for: Self.offlineDataTypes)
        let localData = bytes(in: measurement, for: Self.localDataTypes)
        let totalBytes = Int64(clamping: measurement.totalSize)
        // Everything not reported per type (cookies, session storage, …).
        let other = max(0, totalBytes - httpCache - offlineData - localData)

        return StorageUsage(
            source: .webKit,
            totalBytes: totalBytes,
            bytesByCategory: [
                .httpCache: httpCache,
                .offlineData: offlineData,
                .localData: localData,
                .other: other,
            ]
        )
    }

    private static let httpCacheTypes = [
        WKWebsiteDataTypeDiskCache,
    ]

    private static let offlineDataTypes = [
        WKWebsiteDataTypeFetchCache,
        WKWebsiteDataTypeServiceWorkerRegistrations,
        WKWebsiteDataTypeOfflineWebApplicationCache,
    ]

    private static let localDataTypes = [
        WKWebsiteDataTypeLocalStorage,
        WKWebsiteDataTypeIndexedDBDatabases,
        WKWebsiteDataTypeWebSQLDatabases,
        WKWebsiteDataTypeFileSystem,
    ]

    private func bytes(in measurement: PWAWebsiteDataMeasurement, for types: [String]) -> Int64 {
        types.reduce(0) { total, type in
            total + Int64(clamping: measurement.bytesByDataType[type]?.uint64Value ?? 0)
        }
    }
}
#endif
