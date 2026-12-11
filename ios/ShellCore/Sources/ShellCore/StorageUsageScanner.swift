import Foundation

/// Errors that make a directory scan unusable. A missing root is not an
/// error: it contributes zero bytes.
public enum StorageScanError: Error, Equatable {
    /// The root exists but cannot be enumerated as a directory.
    case rootUnreadable(URL)
}

/// Sums the regular files under one or more roots.
///
/// Files under a directory listed in `categoryDirectories` map to that
/// category; every other file under a root maps to `.other`. Category keys are
/// paths relative to a root (for example `NetworkCache` or
/// `WebKit/WebsiteData/LocalStorage`). Missing roots and missing category
/// directories contribute zero.
public struct StorageUsageScanner: Sendable {
    public let roots: [URL]
    public let categoryDirectories: [String: StorageCategory]

    public init(roots: [URL], categoryDirectories: [String: StorageCategory]) {
        self.roots = roots
        self.categoryDirectories = categoryDirectories
    }

    public func scan() throws -> StorageUsage {
        let fileManager = FileManager.default
        let rules = categoryDirectories.map { (pathComponents($0.key), $0.value) }
        var totalBytes: Int64 = 0
        var totals: [StorageCategory: Int64] = [:]

        for root in roots {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: root.path, isDirectory: &isDirectory) else {
                continue
            }
            guard isDirectory.boolValue else {
                throw StorageScanError.rootUnreadable(root)
            }
            let rootComponents = root.standardizedFileURL.pathComponents
            let resolvedRootComponents = root.resolvingSymlinksInPath().standardizedFileURL.pathComponents
            var enumerationError: Error?
            guard let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: Self.resourceKeys,
                options: [],
                errorHandler: { _, error in
                    enumerationError = error
                    return false
                }
            ) else {
                throw StorageScanError.rootUnreadable(root)
            }

            for case let file as URL in enumerator {
                // A file can vanish while the cache churns; skip it rather
                // than failing the whole source for one raced entry.
                guard let values = try? file.resourceValues(forKeys: Self.resourceKeySet) else {
                    continue
                }
                if values.isSymbolicLink == true {
                    if values.isDirectory == true {
                        enumerator.skipDescendants()
                    }
                    continue
                }
                guard values.isRegularFile == true, let size = values.fileSize else {
                    continue
                }
                let bytes = Int64(size)
                totalBytes += bytes
                let category = category(
                    for: file,
                    rootComponents: rootComponents,
                    resolvedRootComponents: resolvedRootComponents,
                    rules: rules
                )
                totals[category, default: 0] += bytes
            }
            if enumerationError != nil {
                throw StorageScanError.rootUnreadable(root)
            }
        }

        var bytesByCategory: [StorageCategory: Int64] = [:]
        for category in StorageCategory.allCases {
            bytesByCategory[category] = totals[category] ?? 0
        }
        return StorageUsage(
            source: .directoryScan,
            totalBytes: totalBytes,
            bytesByCategory: bytesByCategory
        )
    }

    private typealias Rule = (components: [String], category: StorageCategory)

    private static let resourceKeys: [URLResourceKey] = [
        .isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey, .fileSizeKey
    ]
    private static let resourceKeySet = Set(resourceKeys)

    private func category(
        for file: URL,
        rootComponents: [String],
        resolvedRootComponents: [String],
        rules: [Rule]
    ) -> StorageCategory {
        // `FileManager` may hand back `/private/var/...` for a root passed as
        // `/var/...`; resolving both sides only when the raw prefix misses
        // keeps the common case cheap.
        let relative = relativeComponents(of: file, from: rootComponents)
            ?? relativeComponents(of: file.resolvingSymlinksInPath(), from: resolvedRootComponents)
        guard let relative else {
            return .other
        }

        var match: Rule?
        for rule in rules where relative.count > rule.components.count
            && relative.starts(with: rule.components) {
            if let current = match, rule.components.count <= current.components.count {
                continue
            }
            match = rule
        }
        return match?.category ?? .other
    }

    private func relativeComponents(of url: URL, from rootComponents: [String]) -> [String]? {
        let components = url.standardizedFileURL.pathComponents
        guard components.count > rootComponents.count, components.starts(with: rootComponents) else {
            return nil
        }
        return Array(components.dropFirst(rootComponents.count))
    }

    private func pathComponents(_ path: String) -> [String] {
        path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    }
}
