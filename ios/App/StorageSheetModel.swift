import Combine
import Foundation
import ShellCore

/// Drives the storage and cleanup part of the settings sheet: measures every
/// enabled source in the background, keeps one display state per source, and
/// runs the cleanup tiers.
///
/// A failed source stays failed — it is never replaced by another source's
/// numbers. Measurement results and cleanup transitions are published on the
/// main thread.
final class StorageSheetModel: ObservableObject {
    /// What the sheet currently shows for one source.
    enum SourceState: Equatable {
        case measuring
        case usage(StorageUsage)
        case unavailable
    }

    /// Where the cleanup flow stands. `finished` survives the re-measurement
    /// that follows a cleanup so the sheet can keep showing 「已完成」 and the
    /// manual reload button.
    enum CleanupState: Equatable {
        case idle
        case clearing
        case finished
    }

    /// Sources this build measures, in display order.
    let sources: [StorageSource]

    @Published private(set) var states: [StorageSource: SourceState]
    @Published private(set) var isMeasuring = false
    @Published private(set) var cleanupState: CleanupState = .idle

    private let service: StorageReportService
    /// The measurement in flight, if any. Later `measure()` calls join it
    /// instead of starting a second one.
    private var measurementTask: Task<Void, Never>?

    init(
        service: StorageReportService = StorageProviders.makeReportService(),
        sources: [StorageSource] = StorageProviders.enabledSources
    ) {
        self.service = service
        self.sources = sources
        states = Self.measuringStates(for: sources)
    }

    /// Measures every enabled source. A call made while a measurement is
    /// already running waits for that measurement instead of starting
    /// another. Measurement is never started while a cleanup is deleting
    /// data, so the post-cleanup measurement is always fresh.
    func measure() async {
        let task = await MainActor.run { () -> Task<Void, Never>? in
            guard !isCleaning else { return nil }
            if let measurementTask {
                return measurementTask
            }
            isMeasuring = true
            states = Self.measuringStates(for: sources)
            let task = Task { [weak self] in
                guard let self else { return }
                let report = await self.service.measure()
                await MainActor.run {
                    var next: [StorageSource: SourceState] = [:]
                    for source in self.sources {
                        if case .usage(let usage)? = report.measurement(for: source) {
                            next[source] = .usage(usage)
                        } else {
                            next[source] = .unavailable
                        }
                    }
                    self.states = next
                    self.isMeasuring = false
                    self.measurementTask = nil
                }
            }
            measurementTask = task
            return task
        }
        await task?.value
    }

    /// Removes one tier of website data, then re-measures. A call made while
    /// a cleanup is already running is ignored.
    func clean(_ tier: WebsiteDataCleanupTier) async {
        let start = await MainActor.run { () -> (started: Bool, inFlight: Task<Void, Never>?) in
            guard !isCleaning else { return (false, nil) }
            cleanupState = .clearing
            return (true, measurementTask)
        }
        guard start.started else { return }

        // Let a measurement that started before the cleanup finish first, so
        // its stale numbers cannot land on top of the post-cleanup ones.
        await start.inFlight?.value
        await WebsiteDataCleaner.remove(tier)
        await MainActor.run {
            cleanupState = .finished
        }
        await measure()
    }

    func state(for source: StorageSource) -> SourceState {
        states[source] ?? .unavailable
    }

    /// True while a cleanup is deleting data; the sheet disables the cleanup
    /// buttons and shows progress.
    var isCleaning: Bool {
        if case .clearing = cleanupState { return true }
        return false
    }

    /// True once a cleanup completed and before another one starts.
    var didFinishCleanup: Bool {
        if case .finished = cleanupState { return true }
        return false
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
