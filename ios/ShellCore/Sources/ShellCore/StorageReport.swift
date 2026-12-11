import Foundation

/// The result of measuring every enabled source. Each enabled source keeps its
/// own outcome: a failure never borrows the other source's numbers.
public struct StorageReport: Equatable, Sendable {
    /// One source's outcome. Failures are retained so the UI can show
    /// "unavailable" for that source instead of hiding it.
    public enum Measurement: Equatable, Sendable {
        case usage(StorageUsage)
        case failed
    }

    public let enabledSources: Set<StorageSource>
    private let measurements: [StorageSource: Measurement]

    public init(
        enabledSources: Set<StorageSource>,
        measurements: [StorageSource: Measurement]
    ) {
        self.enabledSources = enabledSources
        self.measurements = measurements
    }

    /// The recorded outcome for an enabled source; `nil` when the source is
    /// not enabled in this build.
    public func measurement(for source: StorageSource) -> Measurement? {
        measurements[source]
    }

    /// Successful usage for a source, or `nil` when it failed or is disabled.
    public func usage(for source: StorageSource) -> StorageUsage? {
        Self.usage(from: measurements[source])
    }

    /// Successful measurements only, keyed by source.
    public var usages: [StorageSource: StorageUsage] {
        measurements.compactMapValues { Self.usage(from: $0) }
    }

    /// True when no source produced a usable measurement.
    public var isEmpty: Bool {
        usages.isEmpty
    }

    private static func usage(from measurement: Measurement?) -> StorageUsage? {
        guard case .usage(let usage) = measurement else {
            return nil
        }
        return usage
    }
}
