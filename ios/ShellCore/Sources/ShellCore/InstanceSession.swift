import Foundation

/// Lifecycle state of a card's instance. Closing a card deletes it; it is not a state.
public enum InstanceState: String, Equatable, Codable {
    case running
    case evicted
    case notOpen
}

/// One opened sub-app instance. Identified by `entryPath` in the domain sense,
/// with `id` distinguishing same-path instances.
public struct Instance: Identifiable, Equatable {
    public let id: UUID
    public let entryPath: String
    public var lastPath: String
    public var title: String?
    public var icon: String?
    public let ordinal: Int
    public var lastUsed: Int
    public var state: InstanceState
}

/// The persisted session model: only non-deleted cards plus per-entry ordinal
/// counters. Restored sessions always come back as `notOpen`.
public struct SessionSnapshot: Equatable, Codable {
    public struct Card: Equatable, Codable {
        public let id: UUID
        public let entryPath: String
        public let ordinal: Int
        public let lastPath: String
        public let title: String?
        public let lastUsed: Int

        public init(
            id: UUID,
            entryPath: String,
            ordinal: Int,
            lastPath: String,
            title: String?,
            lastUsed: Int
        ) {
            self.id = id
            self.entryPath = entryPath
            self.ordinal = ordinal
            self.lastPath = lastPath
            self.title = title
            self.lastUsed = lastUsed
        }
    }

    public let cards: [Card]
    public let ordinalCounts: [String: Int]

    public init(cards: [Card], ordinalCounts: [String: Int]) {
        self.cards = cards
        self.ordinalCounts = ordinalCounts
    }
}

/// Persists the session snapshot. Injected so the model stays free of storage details.
public protocol SessionStorage {
    func read() -> SessionSnapshot?
    func write(_ snapshot: SessionSnapshot)
}

/// Result of submitting a path from the address bar.
public enum AddressBarOpenOutcome: Equatable {
    /// An instance was opened or reused directly.
    case opened(Instance)
    /// Running instances already exist for this path; the caller should let the
    /// user choose one, or explicitly create a new same-path instance.
    case choose([Instance])
}

/// Pure instance session state machine: cards, MRU ordering, ordinals, LRU,
/// and session persistence. Free of WebKit/UIKit.
public final class InstanceSession {
    private let settings: AppSettings
    private let storage: SessionStorage
    private var instances: [Instance] = []
    private var ordinalCounts: [String: Int] = [:]
    private var lastUsedCounter = 0
    private var retainedCountObserverID: UUID?

    public private(set) var currentInstanceID: Instance.ID?

    /// Called when an instance transitions from running to evicted so the host
    /// can tear down its WebView.
    public var onInstanceEvicted: ((Instance.ID) -> Void)?

    public init(settings: AppSettings, storage: SessionStorage) {
        self.settings = settings
        self.storage = storage
        if let snapshot = storage.read() {
            instances = snapshot.cards.map { card in
                Instance(
                    id: card.id,
                    entryPath: card.entryPath,
                    lastPath: card.lastPath,
                    title: card.title,
                    icon: nil,
                    ordinal: card.ordinal,
                    lastUsed: card.lastUsed,
                    state: .notOpen
                )
            }
            ordinalCounts = snapshot.ordinalCounts
            for card in snapshot.cards {
                ordinalCounts[card.entryPath] = max(ordinalCounts[card.entryPath] ?? 0, card.ordinal)
            }
            lastUsedCounter = snapshot.cards.map(\.lastUsed).max() ?? 0
        }
        retainedCountObserverID = settings.addRetainedInstanceCountObserver { [weak self] _ in
            guard let self else { return }
            if self.enforceRetentionLimit() {
                self.persist()
            }
        }
    }

    deinit {
        if let id = retainedCountObserverID {
            settings.removeRetainedInstanceCountObserver(id)
        }
    }

    /// Cards in most-recently-used-first order.
    public var cards: [Instance] {
        instances.sorted(by: Self.isMoreRecent)
    }

    public var currentInstance: Instance? {
        guard let id = currentInstanceID else { return nil }
        return instances.first { $0.id == id }
    }

    public var isShowingStartPage: Bool {
        currentInstanceID == nil
    }

    public func instance(_ id: Instance.ID) -> Instance? {
        instances.first { $0.id == id }
    }

    /// Running instances in most-recently-used-first order.
    public var runningInstances: [Instance] {
        instances.filter { $0.state == .running }.sorted(by: Self.isMoreRecent)
    }

    /// The target of 「上一个 app」: the most recently used running instance
    /// other than the current one. Nil when fewer than two running instances
    /// exist, meaning the command is disabled.
    public var previousAppTarget: Instance? {
        let running = runningInstances
        guard running.count >= 2 else { return nil }
        return running.first { $0.id != currentInstanceID }
    }

    /// Toggle back to the previous app. Activation updates the most-recent
    /// order, so calling this twice returns to the starting instance.
    @discardableResult
    public func switchToPreviousApp() -> Instance? {
        guard let target = previousAppTarget else { return nil }
        return activate(target.id)
    }

    /// Restore the most recently used card as a running instance on launch.
    /// Returns nil when no cards were restored, leaving the caller on the
    /// start page. Reactivation applies the usual placeholder loading rule
    /// (`lastPath` falling back to `entryPath`) and bumps recent-use order.
    @discardableResult
    public func restoreOnLaunch() -> Instance? {
        guard let mostRecent = cards.first else { return nil }
        return activate(mostRecent.id)
    }

    /// Running instances for `path`, most recently used first.
    public func runningInstances(forPath path: String) -> [Instance] {
        runningInstances.filter { $0.entryPath == path }
    }

    /// Apply the address-bar open rule for `path`.
    @discardableResult
    public func openFromAddressBar(_ path: String) -> AddressBarOpenOutcome {
        let running = runningInstances(forPath: path)
        if !running.isEmpty {
            return .choose(running)
        }
        if let reused = reuseMostRecentPlaceholder(forPath: path) {
            return .opened(reused)
        }
        return .opened(createNewInstance(forPath: path))
    }

    /// Apply the recent-visit tap rule: switch to the most recently used
    /// running instance, reuse the most recent placeholder, or create a new one.
    @discardableResult
    public func openFromRecentVisit(_ path: String) -> Instance {
        if let running = runningInstances(forPath: path).first,
           let activated = activate(running.id) {
            return activated
        }
        if let reused = reuseMostRecentPlaceholder(forPath: path) {
            return reused
        }
        return createNewInstance(forPath: path)
    }

    /// Explicitly create a new running instance for `path`, even if a running
    /// instance or placeholder for the same path already exists.
    @discardableResult
    public func createNewInstance(forPath path: String) -> Instance {
        let ordinal = (ordinalCounts[path] ?? 0) + 1
        ordinalCounts[path] = ordinal
        lastUsedCounter += 1
        let instance = Instance(
            id: UUID(),
            entryPath: path,
            lastPath: path,
            title: nil,
            icon: nil,
            ordinal: ordinal,
            lastUsed: lastUsedCounter,
            state: .running
        )
        instances.append(instance)
        currentInstanceID = instance.id
        enforceRetentionLimit()
        persist()
        return instance
    }

    /// Activate a card: switch to a running instance, or reload a placeholder.
    @discardableResult
    public func activate(_ id: Instance.ID) -> Instance? {
        guard let index = instances.firstIndex(where: { $0.id == id }) else { return nil }
        switch instances[index].state {
        case .running:
            break
        case .evicted, .notOpen:
            instances[index].lastPath = Self.effectiveLoadPath(for: instances[index])
            instances[index].state = .running
        }
        lastUsedCounter += 1
        instances[index].lastUsed = lastUsedCounter
        currentInstanceID = id
        enforceRetentionLimit()
        persist()
        return instances[index]
    }

    /// Record an in-page navigation for the current instance. Updates only the
    /// last loaded path and title; never creates a card or switches instances.
    public func recordPageLoad(path: String, title: String?) {
        guard let id = currentInstanceID,
              let index = instances.firstIndex(where: { $0.id == id }),
              Self.isFixedHostRelativePath(path) else { return }
        instances[index].lastPath = path
        instances[index].title = title
        persist()
    }

    /// Close (delete) a card. Closing the current instance activates the most
    /// recently used remaining running instance, or enters the start page when
    /// no running instance remains. Placeholders are untouched unless closed.
    public func close(_ id: Instance.ID) {
        guard let index = instances.firstIndex(where: { $0.id == id }) else { return }
        let wasCurrent = currentInstanceID == id
        instances.remove(at: index)
        if wasCurrent {
            if let next = instances.enumerated()
                .filter({ $0.element.state == .running })
                .sorted(by: { Self.isMoreRecent($0.element, $1.element) })
                .first {
                lastUsedCounter += 1
                instances[next.offset].lastUsed = lastUsedCounter
                currentInstanceID = instances[next.offset].id
            } else {
                currentInstanceID = nil
            }
        }
        persist()
    }

    @discardableResult
    private func enforceRetentionLimit() -> Bool {
        var didEvict = false
        while runningCount > settings.retainedInstanceCount {
            let victimIndex = instances.enumerated()
                .filter { $0.element.state == .running && $0.element.id != currentInstanceID }
                .sorted(by: { Self.isMoreRecent($0.element, $1.element) })
                .last?
                .offset
            guard let index = victimIndex else { return didEvict }
            instances[index].state = .evicted
            onInstanceEvicted?(instances[index].id)
            didEvict = true
        }
        return didEvict
    }

    private func persist() {
        let snapshotCards = cards.map { instance in
            SessionSnapshot.Card(
                id: instance.id,
                entryPath: instance.entryPath,
                ordinal: instance.ordinal,
                lastPath: instance.lastPath,
                title: instance.title,
                lastUsed: instance.lastUsed
            )
        }
        storage.write(SessionSnapshot(cards: snapshotCards, ordinalCounts: ordinalCounts))
    }

    private var runningCount: Int {
        instances.filter { $0.state == .running }.count
    }

    private func mostRecentPlaceholder(forPath path: String) -> Instance? {
        instances
            .filter { $0.entryPath == path && $0.state != .running }
            .sorted(by: Self.isMoreRecent)
            .first
    }

    private func reuseMostRecentPlaceholder(forPath path: String) -> Instance? {
        guard let placeholder = mostRecentPlaceholder(forPath: path) else { return nil }
        return activate(placeholder.id)
    }

    /// Total order for cards: most recently used first, with a stable tie-break.
    private static func isMoreRecent(_ lhs: Instance, _ rhs: Instance) -> Bool {
        if lhs.lastUsed != rhs.lastUsed {
            return lhs.lastUsed > rhs.lastUsed
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    /// The path to load when reviving a placeholder: the last loaded relative
    /// path when it is still valid on the fixed host, otherwise the entry path.
    private static func effectiveLoadPath(for instance: Instance) -> String {
        isFixedHostRelativePath(instance.lastPath) ? instance.lastPath : instance.entryPath
    }

    private static func isFixedHostRelativePath(_ path: String) -> Bool {
        guard path.hasPrefix("/"), !path.hasPrefix("//") else { return false }
        let core = ShellCore()
        guard let url = try? core.resolvePath(path) else { return false }
        return core.isOnFixedHost(url)
    }
}
