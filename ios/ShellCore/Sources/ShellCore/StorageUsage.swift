import Foundation

/// Where a storage measurement came from. The shell can show both at once
/// (SPI build) or only the directory scan (public build).
public enum StorageSource: String, CaseIterable, Sendable {
    case webKit
    case directoryScan
}

/// The four buckets the storage sheet reports.
public enum StorageCategory: String, CaseIterable, Sendable {
    case httpCache
    case offlineData
    case localData
    case other
}

/// One source's measurement of website data on disk.
public struct StorageUsage: Equatable, Sendable {
    public let source: StorageSource
    public let totalBytes: Int64
    public let bytesByCategory: [StorageCategory: Int64]

    public init(
        source: StorageSource,
        totalBytes: Int64,
        bytesByCategory: [StorageCategory: Int64]
    ) {
        self.source = source
        self.totalBytes = totalBytes
        self.bytesByCategory = bytesByCategory
    }

    /// Bytes in a category; missing keys read as zero.
    public func bytes(for category: StorageCategory) -> Int64 {
        bytesByCategory[category] ?? 0
    }
}
