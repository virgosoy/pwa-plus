import ShellCore

/// Builds the measurement service for the current variant.
///
/// The public build enables directory scanning only. The SPI build enables
/// both sources; neither source ever substitutes for the other.
enum StorageProviders {
    static func makeReportService() -> StorageReportService {
        var providers: [StorageSource: any StorageUsageProviding] = [
            .directoryScan: DirectoryStorageUsageProvider()
        ]
        #if PWA_STORAGE_SPI
        providers[.webKit] = WebKitStorageUsageProvider()
        #endif
        return StorageReportService(providers: providers)
    }
}
