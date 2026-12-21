import XCTest
@testable import ShellCore

final class InstanceSessionTests: XCTestCase {
    private func makeSession(
        settings: AppSettings = AppSettings(storage: InMemoryAppSettingsStorage()),
        storage: InMemorySessionStorage = InMemorySessionStorage()
    ) -> InstanceSession {
        InstanceSession(settings: settings, storage: storage)
    }

    func testCreatingInstanceAddsRunningCurrentCard() {
        let session = makeSession()

        let instance = session.createNewInstance(forPath: "/pwa-plus/a/")

        XCTAssertEqual(session.cards.count, 1)
        XCTAssertEqual(instance.entryPath, "/pwa-plus/a/")
        XCTAssertEqual(instance.lastPath, "/pwa-plus/a/")
        XCTAssertEqual(instance.ordinal, 1)
        XCTAssertEqual(instance.state, .running)
        XCTAssertNil(instance.title)
        XCTAssertNil(instance.icon)
        XCTAssertEqual(session.currentInstanceID, instance.id)
        XCTAssertEqual(session.currentInstance?.id, instance.id)
        XCTAssertFalse(session.isShowingStartPage)
    }

    func testSameEntryPathOrdinalsIncrementAndOtherPathsStartAtOne() {
        let session = makeSession()

        let first = session.createNewInstance(forPath: "/pwa-plus/a/")
        let second = session.createNewInstance(forPath: "/pwa-plus/a/")
        let other = session.createNewInstance(forPath: "/pwa-plus/b/")

        XCTAssertEqual(first.ordinal, 1)
        XCTAssertEqual(second.ordinal, 2)
        XCTAssertEqual(other.ordinal, 1)
    }

    func testCardsAreMostRecentlyUsedFirstAndActivationMovesCardToFront() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")

        XCTAssertEqual(session.cards.map(\.id), [b.id, a.id])

        let activated = session.activate(a.id)

        XCTAssertEqual(activated?.id, a.id)
        XCTAssertEqual(session.cards.map(\.id), [a.id, b.id])
        XCTAssertEqual(session.currentInstanceID, a.id)
    }

    func testPageNavigationUpdatesCurrentInstancePathAndTitleWithoutAddingCard() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")

        session.recordPageLoad(path: "/pwa-plus/a/page2", title: "Page 2")

        let updated = session.instance(a.id)
        XCTAssertEqual(updated?.entryPath, "/pwa-plus/a/")
        XCTAssertEqual(updated?.lastPath, "/pwa-plus/a/page2")
        XCTAssertEqual(updated?.title, "Page 2")
        XCTAssertEqual(session.cards.count, 1)
        XCTAssertEqual(session.currentInstanceID, a.id)
    }

    func testExceedingRetentionLimitEvictsLeastRecentlyUsedNonCurrentCard() {
        let session = makeSession()
        var evictedIDs: [UUID] = []
        session.onInstanceEvicted = { evictedIDs.append($0) }

        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        session.createNewInstance(forPath: "/pwa-plus/c/")
        session.createNewInstance(forPath: "/pwa-plus/d/")
        let e = session.createNewInstance(forPath: "/pwa-plus/e/")

        XCTAssertEqual(session.instance(a.id)?.state, .evicted)
        XCTAssertEqual(session.instance(b.id)?.state, .running)
        XCTAssertEqual(session.cards.count, 5)
        XCTAssertEqual(session.currentInstanceID, e.id)
        XCTAssertEqual(evictedIDs, [a.id])
    }

    func testEvictionSkipsCurrentInstance() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        session.createNewInstance(forPath: "/pwa-plus/c/")
        session.createNewInstance(forPath: "/pwa-plus/d/")
        session.activate(a.id)

        session.createNewInstance(forPath: "/pwa-plus/e/")

        XCTAssertEqual(session.instance(a.id)?.state, .running)
        XCTAssertEqual(session.instance(b.id)?.state, .evicted)
    }

    func testLoweringRetainedInstanceCountImmediatelyEvictsExcessNonCurrentInstances() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        let session = makeSession(settings: settings)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        let c = session.createNewInstance(forPath: "/pwa-plus/c/")

        settings.retainedInstanceCount = 2

        XCTAssertEqual(session.instance(a.id)?.state, .evicted)
        XCTAssertEqual(session.instance(b.id)?.state, .running)
        XCTAssertEqual(session.instance(c.id)?.state, .running)
        XCTAssertEqual(session.cards.count, 3)

        settings.retainedInstanceCount = 1

        XCTAssertEqual(session.instance(b.id)?.state, .evicted)
        XCTAssertEqual(session.instance(c.id)?.state, .running)
        XCTAssertEqual(session.cards.count, 3)
    }

    func testLoweringRetainedInstanceCountNotifiesEvictionCallbacks() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        let session = makeSession(settings: settings)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        let c = session.createNewInstance(forPath: "/pwa-plus/c/")
        var evictedIDs: [UUID] = []
        session.onInstanceEvicted = { evictedIDs.append($0) }

        settings.retainedInstanceCount = 1

        XCTAssertEqual(evictedIDs, [a.id, b.id])
        XCTAssertEqual(session.instance(c.id)?.state, .running)
        XCTAssertEqual(session.currentInstanceID, c.id)
    }

    func testActivatingEvictedCardReloadsLastPathAndBecomesRunning() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        let session = makeSession(settings: settings)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        session.recordPageLoad(path: "/pwa-plus/a/detail", title: "Detail")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        settings.retainedInstanceCount = 1
        XCTAssertEqual(session.instance(a.id)?.state, .evicted)

        let reused = session.activate(a.id)

        XCTAssertEqual(reused?.state, .running)
        XCTAssertEqual(reused?.lastPath, "/pwa-plus/a/detail")
        XCTAssertEqual(reused?.title, "Detail")
        XCTAssertEqual(session.currentInstanceID, a.id)
        XCTAssertEqual(session.instance(b.id)?.state, .evicted)
        XCTAssertEqual(session.cards.count, 2)
    }

    func testReusingPlaceholderWithExternalLastPathFallsBackToEntryPath() {
        let id = UUID()
        let snapshot = SessionSnapshot(
            cards: [
                .init(
                    id: id,
                    entryPath: "/pwa-plus/a/",
                    ordinal: 1,
                    lastPath: "https://evil.example/x",
                    title: "Stale",
                    lastUsed: 1
                )
            ],
            ordinalCounts: ["/pwa-plus/a/": 1]
        )
        let session = makeSession(storage: InMemorySessionStorage(snapshot))

        let reused = session.activate(id)

        XCTAssertEqual(reused?.state, .running)
        XCTAssertEqual(reused?.entryPath, "/pwa-plus/a/")
        XCTAssertEqual(reused?.lastPath, "/pwa-plus/a/")
        XCTAssertEqual(session.cards.count, 1)
        XCTAssertEqual(session.currentInstanceID, id)
    }

    func testAddressBarOpenCreatesNewRunningInstanceWhenPathHasNoCards() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")

        let outcome = session.openFromAddressBar("/pwa-plus/b/")

        guard case .opened(let b) = outcome else {
            return XCTFail("expected a new instance to be opened")
        }
        XCTAssertEqual(b.entryPath, "/pwa-plus/b/")
        XCTAssertEqual(b.state, .running)
        XCTAssertEqual(session.currentInstanceID, b.id)
        XCTAssertEqual(session.instance(a.id)?.state, .running)
    }

    func testAddressBarOpenWithRunningInstancesReturnsThemMostRecentFirstWithoutChangingState() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/a/")
        let c = session.createNewInstance(forPath: "/pwa-plus/b/")
        let orderBefore = session.cards.map(\.id)

        let outcome = session.openFromAddressBar("/pwa-plus/a/")

        guard case .choose(let choices) = outcome else {
            return XCTFail("expected a choice between running instances")
        }
        XCTAssertEqual(choices.map(\.id), [b.id, a.id])
        XCTAssertEqual(session.currentInstanceID, c.id)
        XCTAssertEqual(session.cards.map(\.id), orderBefore)
    }

    func testAddressBarOpenWithOnlyPlaceholdersReusesMostRecentPlaceholder() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        settings.retainedInstanceCount = 1
        let session = makeSession(settings: settings)
        let a1 = session.createNewInstance(forPath: "/pwa-plus/a/")
        let a2 = session.createNewInstance(forPath: "/pwa-plus/a/")
        let other = session.createNewInstance(forPath: "/pwa-plus/b/")
        XCTAssertEqual(session.instance(a1.id)?.state, .evicted)
        XCTAssertEqual(session.instance(a2.id)?.state, .evicted)

        let outcome = session.openFromAddressBar("/pwa-plus/a/")

        guard case .opened(let reused) = outcome else {
            return XCTFail("expected the placeholder to be reused")
        }
        XCTAssertEqual(reused.id, a2.id)
        XCTAssertEqual(reused.state, .running)
        XCTAssertEqual(session.currentInstanceID, a2.id)
        XCTAssertEqual(session.cards.count, 3)
        XCTAssertEqual(session.instance(a1.id)?.state, .evicted)
        XCTAssertEqual(session.instance(other.id)?.state, .evicted)
    }

    func testRecentVisitTapSwitchesToMostRecentlyUsedRunningInstance() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/a/")
        let c = session.createNewInstance(forPath: "/pwa-plus/b/")

        let opened = session.openFromRecentVisit("/pwa-plus/a/")

        XCTAssertEqual(opened.id, b.id)
        XCTAssertEqual(session.currentInstanceID, b.id)
        XCTAssertEqual(session.cards.map(\.id), [b.id, c.id, a.id])
    }

    func testRecentVisitTapCreatesNewInstanceWhenPathHasNoCards() {
        let session = makeSession()

        let opened = session.openFromRecentVisit("/pwa-plus/a/")

        XCTAssertEqual(opened.entryPath, "/pwa-plus/a/")
        XCTAssertEqual(opened.state, .running)
        XCTAssertEqual(session.cards.count, 1)
        XCTAssertEqual(session.currentInstanceID, opened.id)
    }

    func testRecentVisitTapReusesPlaceholderWhenNoRunningInstanceExists() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        let session = makeSession(settings: settings)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        session.createNewInstance(forPath: "/pwa-plus/b/")
        settings.retainedInstanceCount = 1
        session.createNewInstance(forPath: "/pwa-plus/c/")
        XCTAssertEqual(session.instance(a.id)?.state, .evicted)

        let opened = session.openFromRecentVisit("/pwa-plus/a/")

        XCTAssertEqual(opened.id, a.id)
        XCTAssertEqual(opened.state, .running)
        XCTAssertEqual(session.cards.count, 3)
        XCTAssertEqual(session.currentInstanceID, a.id)
    }

    func testExplicitlyCreatingSamePathInstanceAddsSecondRunningCard() {
        let session = makeSession()
        let first = session.createNewInstance(forPath: "/pwa-plus/a/")
        let second = session.createNewInstance(forPath: "/pwa-plus/a/")

        XCTAssertEqual(first.ordinal, 1)
        XCTAssertEqual(second.ordinal, 2)
        XCTAssertEqual(session.instance(first.id)?.state, .running)
        XCTAssertEqual(second.state, .running)
        XCTAssertEqual(session.cards.count, 2)
        XCTAssertEqual(session.currentInstanceID, second.id)
    }

    func testClosingNonCurrentCardRemovesItWithoutChangingCurrentInstance() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        let c = session.createNewInstance(forPath: "/pwa-plus/c/")

        session.close(b.id)

        XCTAssertEqual(session.cards.map(\.id), [c.id, a.id])
        XCTAssertEqual(session.currentInstanceID, c.id)
    }

    func testClosingCurrentCardActivatesMostRecentRemainingRunningInstance() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        let c = session.createNewInstance(forPath: "/pwa-plus/c/")
        session.activate(a.id)
        XCTAssertEqual(session.currentInstanceID, a.id)

        session.close(a.id)

        XCTAssertEqual(session.cards.map(\.id), [c.id, b.id])
        XCTAssertEqual(session.currentInstanceID, c.id)
        XCTAssertEqual(session.currentInstance?.state, .running)
    }

    func testClosingLastRunningCardEntersStartPageWhileKeepingPlaceholders() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        settings.retainedInstanceCount = 1
        let session = makeSession(settings: settings)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        XCTAssertEqual(session.instance(a.id)?.state, .evicted)

        session.close(b.id)

        XCTAssertNil(session.currentInstanceID)
        XCTAssertNil(session.currentInstance)
        XCTAssertTrue(session.isShowingStartPage)
        XCTAssertEqual(session.cards.map(\.id), [a.id])
        XCTAssertEqual(session.instance(a.id)?.state, .evicted)
    }

    func testClosingPlaceholderCardRemovesIt() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        settings.retainedInstanceCount = 1
        let session = makeSession(settings: settings)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")

        session.close(a.id)

        XCTAssertEqual(session.cards.map(\.id), [b.id])
        XCTAssertEqual(session.currentInstanceID, b.id)
    }

    func testSessionWritesOnlyNonDeletedCardsToSnapshot() {
        let storage = InMemorySessionStorage()
        let session = makeSession(storage: storage)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        session.recordPageLoad(path: "/pwa-plus/b/detail", title: "Detail")

        session.close(a.id)

        let snapshot = storage.saved
        XCTAssertEqual(snapshot?.cards.count, 1)
        XCTAssertEqual(snapshot?.cards.first?.id, b.id)
        XCTAssertEqual(snapshot?.cards.first?.entryPath, "/pwa-plus/b/")
        XCTAssertEqual(snapshot?.cards.first?.ordinal, 1)
        XCTAssertEqual(snapshot?.cards.first?.lastPath, "/pwa-plus/b/detail")
        XCTAssertEqual(snapshot?.cards.first?.title, "Detail")
        XCTAssertEqual(snapshot?.cards.first?.lastUsed, b.lastUsed)
        XCTAssertEqual(snapshot?.ordinalCounts["/pwa-plus/a/"], 1)
        XCTAssertEqual(snapshot?.ordinalCounts["/pwa-plus/b/"], 1)
    }

    func testRestoringSessionRestoresCardsAsNotOpenKeepingOrderAndFields() {
        let storage = InMemorySessionStorage()
        let first = makeSession(storage: storage)
        let a = first.createNewInstance(forPath: "/pwa-plus/a/")
        first.recordPageLoad(path: "/pwa-plus/a/detail", title: "Detail")
        let b = first.createNewInstance(forPath: "/pwa-plus/b/")

        let restored = makeSession(storage: storage)

        XCTAssertNil(restored.currentInstanceID)
        XCTAssertTrue(restored.isShowingStartPage)
        XCTAssertEqual(restored.cards.map(\.id), [b.id, a.id])
        let restoredA = restored.instance(a.id)
        XCTAssertEqual(restoredA?.state, .notOpen)
        XCTAssertEqual(restoredA?.entryPath, "/pwa-plus/a/")
        XCTAssertEqual(restoredA?.lastPath, "/pwa-plus/a/detail")
        XCTAssertEqual(restoredA?.title, "Detail")
        XCTAssertEqual(restoredA?.ordinal, 1)
        XCTAssertEqual(restored.instance(b.id)?.state, .notOpen)
    }

    func testClosedCardIsNotRestoredAndOrdinalCounterContinues() {
        let storage = InMemorySessionStorage()
        let first = makeSession(storage: storage)
        let a1 = first.createNewInstance(forPath: "/pwa-plus/a/")
        let a2 = first.createNewInstance(forPath: "/pwa-plus/a/")
        first.close(a1.id)

        let restored = makeSession(storage: storage)

        XCTAssertEqual(restored.cards.map(\.id), [a2.id])
        XCTAssertEqual(restored.cards.first?.state, .notOpen)
        XCTAssertEqual(restored.cards.first?.ordinal, 2)
        let a3 = restored.createNewInstance(forPath: "/pwa-plus/a/")
        XCTAssertEqual(a3.ordinal, 3)
        XCTAssertEqual(restored.cards.map(\.id), [a3.id, a2.id])
    }

    func testActivationPersistsUpdatedMostRecentOrder() {
        let storage = InMemorySessionStorage()
        let session = makeSession(storage: storage)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")

        session.activate(a.id)

        XCTAssertEqual(storage.saved?.cards.map(\.id), [a.id, b.id])
        let restored = makeSession(storage: storage)
        XCTAssertEqual(restored.cards.map(\.id), [a.id, b.id])
    }

    func testAddressBarOpenListsOnlyRunningInstancesForPath() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        settings.retainedInstanceCount = 2
        let session = makeSession(settings: settings)
        let a1 = session.createNewInstance(forPath: "/pwa-plus/a/")
        let a2 = session.createNewInstance(forPath: "/pwa-plus/a/")
        session.createNewInstance(forPath: "/pwa-plus/b/")
        XCTAssertEqual(session.instance(a1.id)?.state, .evicted)

        let outcome = session.openFromAddressBar("/pwa-plus/a/")

        guard case .choose(let choices) = outcome else {
            return XCTFail("expected a choice between running instances")
        }
        XCTAssertEqual(choices.map(\.id), [a2.id])
    }

    func testPlaceholdersHaveNoCountLimit() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        settings.retainedInstanceCount = 1
        let session = makeSession(settings: settings)
        var running: Instance?
        for index in 0..<8 {
            running = session.createNewInstance(forPath: "/pwa-plus/a\(index)/")
        }

        XCTAssertEqual(session.cards.count, 8)
        XCTAssertEqual(session.cards.filter { $0.state == .running }.map(\.id), [running?.id])
        XCTAssertEqual(session.cards.filter { $0.state == .evicted }.count, 7)
    }

    func testReusingRestoredNotOpenCardLoadsValidLastPath() {
        let storage = InMemorySessionStorage()
        let first = makeSession(storage: storage)
        let a = first.createNewInstance(forPath: "/pwa-plus/a/")
        first.recordPageLoad(path: "/pwa-plus/a/detail", title: "Detail")
        let restored = makeSession(storage: storage)
        XCTAssertEqual(restored.instance(a.id)?.state, .notOpen)

        let reused = restored.activate(a.id)

        XCTAssertEqual(reused?.state, .running)
        XCTAssertEqual(reused?.lastPath, "/pwa-plus/a/detail")
        XCTAssertEqual(reused?.title, "Detail")
        XCTAssertEqual(restored.cards.count, 1)
        XCTAssertEqual(restored.currentInstanceID, a.id)
    }

    func testOrdinalIsNotReusedAfterClosingAllCardsForPathAndRestoring() {
        let storage = InMemorySessionStorage()
        let first = makeSession(storage: storage)
        let a1 = first.createNewInstance(forPath: "/pwa-plus/a/")
        first.close(a1.id)
        XCTAssertTrue(first.cards.isEmpty)

        let restored = makeSession(storage: storage)
        XCTAssertTrue(restored.cards.isEmpty)
        let a2 = restored.createNewInstance(forPath: "/pwa-plus/a/")

        XCTAssertEqual(a2.ordinal, 2)
    }

    func testPageNavigationToNonRelativePathIsIgnored() {
        let session = makeSession()
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")

        session.recordPageLoad(
            path: "https://virgosoy.github.io/pwa-plus/a/detail",
            title: "Absolute"
        )
        session.recordPageLoad(path: "//virgosoy.github.io/pwa-plus/a/detail", title: "Protocol")

        XCTAssertEqual(session.instance(a.id)?.lastPath, "/pwa-plus/a/")
        XCTAssertNil(session.instance(a.id)?.title)
    }

    func testReusingPlaceholderWithAbsoluteFixedHostLastPathFallsBackToEntryPath() {
        let id = UUID()
        let snapshot = SessionSnapshot(
            cards: [
                .init(
                    id: id,
                    entryPath: "/pwa-plus/a/",
                    ordinal: 1,
                    lastPath: "https://virgosoy.github.io/pwa-plus/a/detail",
                    title: nil,
                    lastUsed: 1
                )
            ],
            ordinalCounts: ["/pwa-plus/a/": 1]
        )
        let session = makeSession(storage: InMemorySessionStorage(snapshot))

        let reused = session.activate(id)

        XCTAssertEqual(reused?.state, .running)
        XCTAssertEqual(reused?.lastPath, "/pwa-plus/a/")
    }

    func testPreviousAppTogglesBetweenTheTwoMostRecentRunningInstances() {
        let session = makeSession()
        session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        let c = session.createNewInstance(forPath: "/pwa-plus/c/")
        XCTAssertEqual(session.currentInstanceID, c.id)

        let firstSwitch = session.switchToPreviousApp()
        XCTAssertEqual(firstSwitch?.id, b.id)
        XCTAssertEqual(session.currentInstanceID, b.id)

        let secondSwitch = session.switchToPreviousApp()
        XCTAssertEqual(secondSwitch?.id, c.id)
        XCTAssertEqual(session.currentInstanceID, c.id)
    }

    func testPreviousAppIsUnavailableWithFewerThanTwoRunningInstances() {
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        settings.retainedInstanceCount = 1
        let session = makeSession(settings: settings)

        XCTAssertNil(session.previousAppTarget)
        XCTAssertNil(session.switchToPreviousApp())

        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        XCTAssertNil(session.previousAppTarget)
        XCTAssertNil(session.switchToPreviousApp())

        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        XCTAssertEqual(session.instance(a.id)?.state, .evicted)
        XCTAssertEqual(session.currentInstanceID, b.id)
        XCTAssertNil(session.previousAppTarget)
        XCTAssertNil(session.switchToPreviousApp())
        XCTAssertEqual(session.currentInstanceID, b.id)
    }

    func testEvictionPersistsAllNonDeletedCardsIncludingEvictedOnes() {
        let storage = InMemorySessionStorage()
        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        settings.retainedInstanceCount = 2
        let session = makeSession(settings: settings, storage: storage)
        let a = session.createNewInstance(forPath: "/pwa-plus/a/")
        let b = session.createNewInstance(forPath: "/pwa-plus/b/")
        let c = session.createNewInstance(forPath: "/pwa-plus/c/")
        XCTAssertEqual(session.instance(a.id)?.state, .evicted)

        XCTAssertEqual(storage.saved?.cards.map(\.id), [c.id, b.id, a.id])

        let restored = makeSession(settings: settings, storage: storage)
        XCTAssertEqual(restored.cards.map(\.id), [c.id, b.id, a.id])
        XCTAssertTrue(restored.cards.allSatisfy { $0.state == .notOpen })
    }

    func testReactivatedRestoredCardParticipatesInLRU() {
        let storage = InMemorySessionStorage()
        let first = makeSession(storage: storage)
        let a = first.createNewInstance(forPath: "/pwa-plus/a/")
        let b = first.createNewInstance(forPath: "/pwa-plus/b/")

        let settings = AppSettings(storage: InMemoryAppSettingsStorage())
        settings.retainedInstanceCount = 2
        let restored = makeSession(settings: settings, storage: storage)
        let reactivated = restored.activate(a.id)
        XCTAssertEqual(reactivated?.state, .running)

        let c = restored.createNewInstance(forPath: "/pwa-plus/c/")
        let d = restored.createNewInstance(forPath: "/pwa-plus/d/")

        XCTAssertEqual(restored.instance(a.id)?.state, .evicted)
        XCTAssertEqual(restored.instance(b.id)?.state, .notOpen)
        XCTAssertEqual(restored.instance(c.id)?.state, .running)
        XCTAssertEqual(restored.instance(d.id)?.state, .running)
        XCTAssertEqual(restored.cards.count, 4)
        XCTAssertEqual(restored.currentInstanceID, d.id)
    }

    func testRestoreOnLaunchWithoutCardsReturnsNilAndStaysOnStartPage() {
        let session = makeSession()

        XCTAssertNil(session.restoreOnLaunch())
        XCTAssertNil(session.currentInstanceID)
        XCTAssertTrue(session.isShowingStartPage)
    }

    func testRestoreOnLaunchActivatesMostRecentlyUsedCardLeavingOthersNotOpen() {
        let storage = InMemorySessionStorage()
        let first = makeSession(storage: storage)
        let a = first.createNewInstance(forPath: "/pwa-plus/a/")
        let b = first.createNewInstance(forPath: "/pwa-plus/b/")
        let c = first.createNewInstance(forPath: "/pwa-plus/c/")
        first.recordPageLoad(path: "/pwa-plus/c/detail", title: "Detail")
        first.activate(a.id)
        // a is now the most recently used card; reopen c last to make it current.
        first.activate(c.id)

        let restored = makeSession(storage: storage)
        let instance = restored.restoreOnLaunch()

        XCTAssertEqual(instance?.id, c.id)
        XCTAssertEqual(instance?.state, .running)
        XCTAssertEqual(instance?.lastPath, "/pwa-plus/c/detail")
        XCTAssertEqual(restored.currentInstanceID, c.id)
        XCTAssertFalse(restored.isShowingStartPage)
        XCTAssertEqual(restored.cards.map(\.id), [c.id, a.id, b.id])
        XCTAssertEqual(restored.instance(a.id)?.state, .notOpen)
        XCTAssertEqual(restored.instance(b.id)?.state, .notOpen)
        XCTAssertEqual(storage.saved?.cards.first?.id, c.id)
    }

    func testRestoreOnLaunchWithUnsafeLastPathFallsBackToEntryPath() {
        let id = UUID()
        let snapshot = SessionSnapshot(
            cards: [
                .init(
                    id: id,
                    entryPath: "/pwa-plus/a/",
                    ordinal: 1,
                    lastPath: "https://evil.example/x",
                    title: nil,
                    lastUsed: 1
                )
            ],
            ordinalCounts: ["/pwa-plus/a/": 1]
        )
        let session = makeSession(storage: InMemorySessionStorage(snapshot))

        let instance = session.restoreOnLaunch()

        XCTAssertEqual(instance?.id, id)
        XCTAssertEqual(instance?.state, .running)
        XCTAssertEqual(instance?.lastPath, "/pwa-plus/a/")
        XCTAssertEqual(session.currentInstanceID, id)
    }
}
