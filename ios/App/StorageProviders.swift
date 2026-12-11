import ShellCore

/// Builds the measurement service for the current variant.
///
/// The public build enables directory scanning only. The SPI build enables
/// both sources; neither source ever substitutes for the other.
enum StorageProviders {
    /// Sources this build measures, in display order. The public build scans
    /// the sandbox directories; the SPI build also asks WebKit.
    static var enabledSources: [StorageSource] {
        #if PWA_STORAGE_SPI
        return [.webKit, .directoryScan]
        #else
        return [.directoryScan]
        #endif
    }

    static func makeReportService() -> StorageReportService {
        var providers: [StorageSource: any StorageUsageProviding] = [:]
        for source in enabledSources {
            if let provider = makeProvider(for: source) {
                providers[source] = provider
            }
        }
        return StorageReportService(providers: providers)
    }

    private static func makeProvider(
        for source: StorageSource
    ) -> (any StorageUsageProviding)? {
        switch source {
        case .directoryScan:
            return DirectoryStorageUsageProvider()
        case .webKit:
            #if PWA_STORAGE_SPI
            return WebKitStorageUsageProvider()
            #else
            return nil
            #endif
        }
    }
}
