import XCTest
@testable import ShellCore

final class InstanceChooserPresentationTests: XCTestCase {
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

    func testEmptyChoicesProduceNoRows() {
        let presentation = InstanceChooserPresentation(
            choices: [],
            currentInstanceID: nil,
            hasImage: { _ in false }
        )

        XCTAssertTrue(presentation.isEmpty)
        XCTAssertEqual(presentation.rows, [])
        XCTAssertEqual(presentation.path, "")
    }

    func testRowsListRunningInstancesMostRecentlyUsedFirstWithOrdinalThumbnailTitleAndPath() {
        let older = makeInstance(
            entryPath: "/pwa-plus/a/",
            lastPath: "/pwa-plus/a/one",
            title: "Docs",
            ordinal: 1,
            lastUsed: 1
        )
        let newer = makeInstance(
            entryPath: "/pwa-plus/a/",
            lastPath: "/pwa-plus/a/two",
            title: nil,
            ordinal: 2,
            lastUsed: 2
        )

        let presentation = InstanceChooserPresentation(
            choices: [older, newer],
            currentInstanceID: older.id,
            hasImage: { $0 == newer.id }
        )

        XCTAssertEqual(presentation.path, "/pwa-plus/a/")
        XCTAssertFalse(presentation.isEmpty)
        XCTAssertEqual(presentation.rows.map(\.id), [newer.id, older.id])

        let newerRow = presentation.rows[0]
        XCTAssertEqual(newerRow.badge, "#2")
        XCTAssertEqual(newerRow.name, "/pwa-plus/a/two")
        XCTAssertEqual(newerRow.currentPath, "/pwa-plus/a/two")
        XCTAssertTrue(newerRow.hasImage)
        XCTAssertFalse(newerRow.isCurrent)

        let olderRow = presentation.rows[1]
        XCTAssertEqual(olderRow.badge, "#1")
        XCTAssertEqual(olderRow.name, "Docs")
        XCTAssertEqual(olderRow.currentPath, "/pwa-plus/a/one")
        XCTAssertFalse(olderRow.hasImage)
        XCTAssertTrue(olderRow.isCurrent)
    }

    func testAccessibilityLabelsIncludeNameBadgePathAndCurrentMarker() {
        let titled = makeInstance(
            lastPath: "/pwa-plus/a/one",
            title: "Docs",
            ordinal: 1
        )
        let untitled = makeInstance(
            lastPath: "/pwa-plus/a/two",
            title: nil,
            ordinal: 2,
            lastUsed: 2
        )
        let blankTitle = makeInstance(
            lastPath: "/pwa-plus/a/three",
            title: "   ",
            ordinal: 3,
            lastUsed: 3
        )

        let presentation = InstanceChooserPresentation(
            choices: [untitled, blankTitle, titled],
            currentInstanceID: titled.id,
            hasImage: { _ in false }
        )

        XCTAssertEqual(presentation.rows.map(\.name), [
            "/pwa-plus/a/three",
            "/pwa-plus/a/two",
            "Docs"
        ])
        XCTAssertEqual(presentation.rows.map(\.accessibilityLabel), [
            "/pwa-plus/a/three #3",
            "/pwa-plus/a/two #2",
            "Docs #1，/pwa-plus/a/one，当前"
        ])
    }
}
