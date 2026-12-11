import Foundation

/// Measures one storage source. The App layer injects directory scanning and,
/// in the SPI build, WebKit.
public protocol StorageUsageProviding: Sendable {
    func measure() async throws -> StorageUsage
}

/// Measures every injected source concurrently. Providers are the source of
/// truth for which sources are enabled: a build that does not inject WebKit
/// simply has no WebKit entry in its report.
public struct StorageReportService: Sendable {
    private let providers: [StorageSource: any StorageUsageProviding]

    public init(providers: [StorageSource: any StorageUsageProviding]) {
        self.providers = providers
    }

    public func measure() async -> StorageReport {
        let providers = self.providers
        let measurements = await withTaskGroup(
            of: (StorageSource, StorageReport.Measurement).self
        ) { group in
            for (source, provider) in providers {
                group.addTask {
                    do {
                        return (source, .usage(try await provider.measure()))
                    } catch {
                        return (source, .failed)
                    }
                }
            }

            var results: [StorageSource: StorageReport.Measurement] = [:]
            for await (source, measurement) in group {
                results[source] = measurement
            }
            return results
        }

        return StorageReport(
            enabledSources: Set(providers.keys),
            measurements: measurements
        )
    }
}
