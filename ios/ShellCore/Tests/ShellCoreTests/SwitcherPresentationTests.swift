import XCTest
@testable import ShellCore

final class SwitcherPresentationTests: XCTestCase {
    private func makeInstance(
        id: UUID = UUID(),
        entryPath: String = "/pwa-plus/a/",
        lastPath: String? = nil,
        title: String? = nil,
        ordinal: Int = 1,
        lastUsed: Int = 1,
        state: InstanceState = .running
    ) -> Instance {
        Instance(
            id: id,
            entryPath: entryPath,
            lastPath: lastPath ?? entryPath,
            title: title,
            icon: nil,
            ordinal: ordinal,
            lastUsed: lastUsed,
            state: state
        )
    }

    func testEmptyCardsProduceNoCards() {
        let presentation = SwitcherPresentation(
            cards: [],
            currentInstanceID: nil,
            hasImage: { _ in false }
        )

        XCTAssertTrue(presentation.isEmpty)
        XCTAssertEqual(presentation.cards, [])
    }

    func testCardsPreserveInputOrderAndMarkCurrentInstance() {
        let older = makeInstance(entryPath: "/pwa-plus/a/", lastUsed: 1)
        let newer = makeInstance(entryPath: "/pwa-plus/b/", lastUsed: 2)

        let presentation = SwitcherPresentation(
            cards: [newer, older],
            currentInstanceID: older.id,
            hasImage: { _ in false }
        )

        XCTAssertEqual(presentation.cards.map(\.id), [newer.id, older.id])
        XCTAssertFalse(presentation.isEmpty)
        XCTAssertFalse(presentation.cards[0].isCurrent)
        XCTAssertTrue(presentation.cards[1].isCurrent)
    }

    func testNamePrefersTitleAndFallsBackToEntryPath() {
        let titled = makeInstance(entryPath: "/pwa-plus/a/", title: "Docs")
        let untitled = makeInstance(entryPath: "/pwa-plus/b/", title: nil)
        let blank = makeInstance(entryPath: "/pwa-plus/c/", title: "   ")

        let presentation = SwitcherPresentation(
            cards: [titled, untitled, blank],
            currentInstanceID: nil,
            hasImage: { _ in false }
        )

        XCTAssertEqual(presentation.cards.map(\.name), ["Docs", "/pwa-plus/b/", "/pwa-plus/c/"])
    }

    func testPreviewReflectsImageAvailabilityStateAndDimming() {
        let running = makeInstance(entryPath: "/pwa-plus/a/", state: .running)
        let evicted = makeInstance(entryPath: "/pwa-plus/b/", state: .evicted)
        let notOpenWithImage = makeInstance(entryPath: "/pwa-plus/c/", state: .notOpen)
        let notOpenWithoutImage = makeInstance(entryPath: "/pwa-plus/d/", state: .notOpen)
        let images: Set<UUID> = [running.id, evicted.id, notOpenWithImage.id]

        let presentation = SwitcherPresentation(
            cards: [running, evicted, notOpenWithImage, notOpenWithoutImage],
            currentInstanceID: running.id,
            hasImage: { images.contains($0) }
        )

        let runningCard = presentation.cards[0]
        XCTAssertEqual(runningCard.preview.state, .running)
        XCTAssertTrue(runningCard.preview.hasImage)
        XCTAssertFalse(runningCard.preview.isDimmed)

        let evictedCard = presentation.cards[1]
        XCTAssertEqual(evictedCard.preview.state, .evicted)
        XCTAssertTrue(evictedCard.preview.hasImage)
        XCTAssertTrue(evictedCard.preview.isDimmed)

        let notOpenImageCard = presentation.cards[2]
        XCTAssertEqual(notOpenImageCard.preview.state, .notOpen)
        XCTAssertTrue(notOpenImageCard.preview.hasImage)
        XCTAssertTrue(notOpenImageCard.preview.isDimmed)

        let notOpenTextCard = presentation.cards[3]
        XCTAssertEqual(notOpenTextCard.preview.state, .notOpen)
        XCTAssertFalse(notOpenTextCard.preview.hasImage)
        XCTAssertFalse(notOpenTextCard.preview.isDimmed)
        XCTAssertEqual(notOpenTextCard.preview.fallbackText, "/pwa-plus/d/")
    }

    func testBadgeAppearsOnlyWhenMultipleCardsShareEntryPath() {
        let firstA = makeInstance(entryPath: "/pwa-plus/a/", ordinal: 1)
        let secondA = makeInstance(entryPath: "/pwa-plus/a/", ordinal: 2)
        let onlyB = makeInstance(entryPath: "/pwa-plus/b/", ordinal: 1)
        let loneC = makeInstance(entryPath: "/pwa-plus/c/", ordinal: 2)

        let presentation = SwitcherPresentation(
            cards: [firstA, secondA, onlyB, loneC],
            currentInstanceID: nil,
            hasImage: { _ in false }
        )

        XCTAssertEqual(presentation.cards.map(\.badge), ["#1", "#2", nil, nil])
    }

    func testStatusTextDescribesRunningEvictedAndNotOpenCards() {
        let running = makeInstance(entryPath: "/pwa-plus/a/", state: .running)
        let evicted = makeInstance(entryPath: "/pwa-plus/b/", state: .evicted)
        let notOpen = makeInstance(entryPath: "/pwa-plus/c/", state: .notOpen)

        let presentation = SwitcherPresentation(
            cards: [running, evicted, notOpen],
            currentInstanceID: running.id,
            hasImage: { _ in false }
        )

        XCTAssertNil(presentation.cards[0].statusText)
        XCTAssertEqual(presentation.cards[1].statusText, "已回收，点按重新加载")
        XCTAssertEqual(presentation.cards[2].statusText, "未打开，点按重新加载")
    }

    func testAccessibilityLabelsIncludeNameBadgeStatusAndCurrentMarker() {
        let current = makeInstance(entryPath: "/pwa-plus/a/", title: "Docs", ordinal: 1)
        let other = makeInstance(entryPath: "/pwa-plus/b/", title: "Mail", ordinal: 1)
        let evicted = makeInstance(
            entryPath: "/pwa-plus/a/",
            title: nil,
            ordinal: 1,
            state: .evicted
        )
        let notOpen = makeInstance(
            entryPath: "/pwa-plus/a/",
            title: "Docs",
            ordinal: 2,
            state: .notOpen
        )

        let presentation = SwitcherPresentation(
            cards: [current, other, evicted, notOpen],
            currentInstanceID: current.id,
            hasImage: { _ in false }
        )

        XCTAssertEqual(presentation.cards.map(\.accessibilityLabel), [
            "Docs #1，当前",
            "Mail",
            "/pwa-plus/a/ #1，已回收，点按重新加载",
            "Docs #2，未打开，点按重新加载"
        ])
    }

    func testCardsAreOrderedMostRecentlyUsedFirst() {
        let older = makeInstance(entryPath: "/pwa-plus/a/", lastUsed: 1)
        let newest = makeInstance(entryPath: "/pwa-plus/c/", lastUsed: 3)
        let middle = makeInstance(entryPath: "/pwa-plus/b/", lastUsed: 2)

        let presentation = SwitcherPresentation(
            cards: [older, newest, middle],
            currentInstanceID: newest.id,
            hasImage: { _ in false }
        )

        XCTAssertEqual(presentation.cards.map(\.id), [newest.id, middle.id, older.id])
    }
}
