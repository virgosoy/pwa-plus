import XCTest
@testable import ShellCore

final class SwitcherPreviewTests: XCTestCase {
    private func makeInstance(
        state: InstanceState,
        title: String? = "Docs",
        entryPath: String = "/pwa-plus/a/"
    ) -> Instance {
        Instance(
            id: UUID(),
            entryPath: entryPath,
            lastPath: entryPath,
            title: title,
            icon: nil,
            ordinal: 1,
            lastUsed: 1,
            state: state
        )
    }

    func testRunningInstanceWithImageIsNotDimmedAndUsesTitleAsFallback() {
        let instance = makeInstance(state: .running, title: "Docs")

        let preview = SwitcherPreview(instance: instance, hasImage: true)

        XCTAssertEqual(preview.instanceID, instance.id)
        XCTAssertEqual(preview.state, .running)
        XCTAssertTrue(preview.hasImage)
        XCTAssertFalse(preview.isDimmed)
        XCTAssertEqual(preview.fallbackText, "Docs")
    }

    func testInstanceWithoutImageFallsBackToEntryPathWhenTitleMissingOrBlank() {
        let untitled = makeInstance(state: .running, title: nil, entryPath: "/pwa-plus/a/")
        let blank = makeInstance(state: .running, title: "   ", entryPath: "/pwa-plus/b/")

        XCTAssertEqual(
            SwitcherPreview(instance: untitled, hasImage: false).fallbackText,
            "/pwa-plus/a/"
        )
        XCTAssertEqual(
            SwitcherPreview(instance: blank, hasImage: false).fallbackText,
            "/pwa-plus/b/"
        )
    }

    func testEvictedAndNotOpenInstancesDimTheirRetainedImage() {
        let evicted = makeInstance(state: .evicted)
        let notOpen = makeInstance(state: .notOpen)

        let evictedPreview = SwitcherPreview(instance: evicted, hasImage: true)
        let notOpenPreview = SwitcherPreview(instance: notOpen, hasImage: true)

        XCTAssertEqual(evictedPreview.state, .evicted)
        XCTAssertTrue(evictedPreview.hasImage)
        XCTAssertTrue(evictedPreview.isDimmed)
        XCTAssertEqual(notOpenPreview.state, .notOpen)
        XCTAssertTrue(notOpenPreview.hasImage)
        XCTAssertTrue(notOpenPreview.isDimmed)
    }

    func testPlaceholderWithoutImageUsesTextFallbackAndIsNotDimmed() {
        let evicted = makeInstance(state: .evicted)
        let notOpen = makeInstance(state: .notOpen)

        let evictedPreview = SwitcherPreview(instance: evicted, hasImage: false)
        let notOpenPreview = SwitcherPreview(instance: notOpen, hasImage: false)

        XCTAssertFalse(evictedPreview.hasImage)
        XCTAssertFalse(evictedPreview.isDimmed)
        XCTAssertEqual(evictedPreview.state, .evicted)
        XCTAssertFalse(notOpenPreview.hasImage)
        XCTAssertFalse(notOpenPreview.isDimmed)
        XCTAssertEqual(notOpenPreview.state, .notOpen)
    }
}
