import Foundation
import WebKit

/// The two cleanup tiers offered by 「存储与清理」. Website data is shared by
/// every sub-app, so both tiers clear the whole default store.
enum WebsiteDataCleanupTier: Equatable {
    /// Caches and offline data only; cookies, localStorage, IndexedDB and
    /// FileSystem survive so the user stays logged in.
    case cacheOnly
    /// Every type `WKWebsiteDataStore.allWebsiteDataTypes()` covers, which
    /// logs every sub-app out.
    case all

    var dataTypes: Set<String> {
        switch self {
        case .cacheOnly:
            return Self.cacheTypes
        case .all:
            return WKWebsiteDataStore.allWebsiteDataTypes()
        }
    }

    /// Removing `FetchCache` also unregisters service workers in WebKit, so
    /// the cache tier signs every sub-app's worker out; it re-registers on
    /// the next online load.
    private static let cacheTypes: Set<String> = [
        WKWebsiteDataTypeDiskCache,
        WKWebsiteDataTypeMemoryCache,
        WKWebsiteDataTypeOfflineWebApplicationCache,
        WKWebsiteDataTypeFetchCache,
        WKWebsiteDataTypeServiceWorkerRegistrations,
    ]
}

/// Deletes website data from the shared default store.
enum WebsiteDataCleaner {
    /// Removes every record of the tier's data types, regardless of when it
    /// was written. Runs the request on the main thread and resumes there
    /// once WebKit finishes.
    @MainActor
    static func remove(_ tier: WebsiteDataCleanupTier) async {
        await withCheckedContinuation { continuation in
            WKWebsiteDataStore.default().removeData(
                ofTypes: tier.dataTypes,
                modifiedSince: .distantPast
            ) {
                // WebKit does not document the completion queue.
                DispatchQueue.main.async {
                    continuation.resume()
                }
            }
        }
    }
}
