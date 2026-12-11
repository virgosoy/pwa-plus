import Combine
import Foundation
import ShellCore

/// Drives the storage sheet: measures every enabled source in the background
/// and keeps one display state per source.
///
/// A failed source stays failed — it is never replaced by another source's
/// numbers. Measurement results are published on the main thread.
final class StorageSheetModel: ObservableObject {
    /// What the sheet currently shows for one source.
    enum SourceState: Equatable {
        case measuring
        case usage(StorageUsage)
        case unavailable
    }

    /// Sources this build measures, in display order.
    let sources: [StorageSource]

    @Published private(set) var states: [StorageSource: SourceState]
    @Published private(set) var isMeasuring = false

    private let service: StorageReportService

    init(
        service: StorageReportService = StorageProviders.makeReportService(),
        sources: [StorageSource] = StorageProviders.enabledSources
    ) {
        self.service = service
        self.sources = sources
        states = Self.measuringStates(for: sources)
    }

    /// Re-measures every enabled source. A call made while a measurement is
    /// already running is ignored.
    func measure() async {
        let started = await MainActor.run { () -> Bool in
            guard !isMeasuring else { return false }
            isMeasuring = true
            states = Self.measuringStates(for: sources)
            return true
        }
        guard started else { return }

        let report = await service.measure()

        await MainActor.run {
            var next: [StorageSource: SourceState] = [:]
            for source in sources {
                if case .usage(let usage)? = report.measurement(for: source) {
                    next[source] = .usage(usage)
                } else {
                    next[source] = .unavailable
                }
            }
            states = next
            isMeasuring = false
        }
    }

    func state(for source: StorageSource) -> SourceState {
        states[source] ?? .unavailable
    }

    /// True when a measurement finished without a usable number from any
    /// source.
    var allSourcesUnavailable: Bool {
        !isMeasuring && sources.allSatisfy { state(for: $0) == .unavailable }
    }

    private static func measuringStates(
        for sources: [StorageSource]
    ) -> [StorageSource: SourceState] {
        Dictionary(uniqueKeysWithValues: sources.map { ($0, .measuring) })
    }
}
