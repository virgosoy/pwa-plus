import Foundation
import XCTest
@testable import ShellCore

final class BridgeTests: XCTestCase {
    func testOpenExternalLinkOpensTheGivenURL() async throws {
        let opener = RecordingExternalLinkOpener()
        let core = ShellCore(linkOpener: opener)

        let result = try await core.handle(
            action: "open_external_link",
            payload: ["url": "https://example.com/article?id=1"]
        )

        XCTAssertEqual(result, .ok)
        XCTAssertEqual(opener.openedURLs, [URL(string: "https://example.com/article?id=1")!])
    }

    func testUnknownActionRejects() async {
        let core = ShellCore(linkOpener: RecordingExternalLinkOpener())

        await assertBridgeThrows(.unknownAction("delete_everything")) {
            try await core.handle(action: "delete_everything", payload: nil)
        }
    }

    func testMalformedMessageBodyRejects() async {
        let core = ShellCore(linkOpener: RecordingExternalLinkOpener())

        await assertBridgeThrows(.invalidMessage) {
            try await core.handle(messageBody: "not a bridge message")
        }
    }

    func testDispatchesFromMessageBody() async throws {
        let opener = RecordingExternalLinkOpener()
        let core = ShellCore(linkOpener: opener)

        let result = try await core.handle(
            messageBody: [
                "action": "open_external_link",
                "payload": ["url": "https://example.com/"],
            ]
        )

        XCTAssertEqual(result, .ok)
        XCTAssertEqual(opener.openedURLs, [URL(string: "https://example.com/")!])
    }

    // MARK: - open_external_link payload

    func testOpenExternalLinkRequiresStringURL() async {
        let core = ShellCore(linkOpener: RecordingExternalLinkOpener())

        await assertBridgeThrows(.invalidPayload("open_external_link requires a string 'url'.")) {
            try await core.handle(action: "open_external_link", payload: ["url": 42])
        }
    }

    func testOpenExternalLinkRequiresAbsoluteHTTPURL() async {
        let core = ShellCore(linkOpener: RecordingExternalLinkOpener())

        await assertBridgeThrows(.invalidPayload("open_external_link needs an absolute http(s) URL.")) {
            try await core.handle(action: "open_external_link", payload: ["url": "/relative"])
        }
    }

    func testOpenExternalLinkRejectsNonHTTPSScheme() async {
        let core = ShellCore(linkOpener: RecordingExternalLinkOpener())

        await assertBridgeThrows(.invalidPayload("open_external_link needs an absolute http(s) URL.")) {
            try await core.handle(action: "open_external_link", payload: ["url": "javascript:alert(1)"])
        }
    }

    func testOpenExternalLinkWithoutAdapterReportsCapabilityUnavailable() async {
        let core = ShellCore()

        await assertBridgeThrows(.capabilityUnavailable("open_external_link")) {
            try await core.handle(action: "open_external_link", payload: ["url": "https://example.com/"])
        }
    }

    // MARK: - Helpers

    private func assertBridgeThrows(
        _ expected: BridgeError,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ body: () async throws -> BridgeResult
    ) async {
        do {
            _ = try await body()
            XCTFail("Expected \(expected), but the call succeeded", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? BridgeError, expected, file: file, line: line)
        }
    }
}

private final class RecordingExternalLinkOpener: ExternalLinkOpening {
    private(set) var openedURLs: [URL] = []

    func open(_ url: URL) {
        openedURLs.append(url)
    }
}
