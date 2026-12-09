import XCTest
@testable import ShellCore

final class ResolvePathTests: XCTestCase {
    private let core = ShellCore()

    // MARK: - Valid relative paths

    func testResolvesMultiSegmentPath() throws {
        let url = try core.resolvePath("/pwa-plus/a/b")

        XCTAssertEqual(url.absoluteString, "https://virgosoy.github.io/pwa-plus/a/b")
    }

    func testResolvesPathWithQuery() throws {
        let url = try core.resolvePath("/pwa-plus/a?tab=one&id=2")

        XCTAssertEqual(url.absoluteString, "https://virgosoy.github.io/pwa-plus/a?tab=one&id=2")
    }

    func testResolvesPathWithoutLeadingSlash() throws {
        let url = try core.resolvePath("pwa-plus/a")

        XCTAssertEqual(url.absoluteString, "https://virgosoy.github.io/pwa-plus/a")
    }

    func testResolvesPathWithFragment() throws {
        let url = try core.resolvePath("/pwa-plus/a#section")

        XCTAssertEqual(url.absoluteString, "https://virgosoy.github.io/pwa-plus/a#section")
    }

    func testAcceptsAbsoluteURLOnFixedHost() throws {
        let url = try core.resolvePath("https://virgosoy.github.io/pwa-plus/a?x=1")

        XCTAssertEqual(url.absoluteString, "https://virgosoy.github.io/pwa-plus/a?x=1")
    }

    // MARK: - Rejected input

    func testRejectsExternalAbsoluteURL() {
        assertThrows(.externalHost("example.com")) {
            try core.resolvePath("https://example.com/pwa-plus/a")
        }
    }

    func testRejectsProtocolRelativeURLToExternalHost() {
        assertThrows(.externalHost("example.com")) {
            try core.resolvePath("//example.com/pwa-plus/a")
        }
    }

    func testRejectsUserInfoSpoofing() {
        assertThrows(.externalHost("evil.example")) {
            try core.resolvePath("https://virgosoy.github.io@evil.example/pwa-plus/a")
        }
    }

    func testRejectsEmptyInput() {
        assertThrows(.emptyInput) {
            try core.resolvePath("")
        }
    }

    func testRejectsWhitespaceOnlyInput() {
        assertThrows(.emptyInput) {
            try core.resolvePath("   \n\t ")
        }
    }

    func testRejectsPathTraversal() {
        assertThrows(.pathTraversal) {
            try core.resolvePath("/pwa-plus/../secret")
        }
    }

    func testRejectsPercentEncodedPathTraversal() {
        assertThrows(.pathTraversal) {
            try core.resolvePath("/pwa-plus/%2e%2E/secret")
        }
    }

    func testRejectsPathTraversalInAbsoluteURL() {
        assertThrows(.pathTraversal) {
            try core.resolvePath("https://virgosoy.github.io/pwa-plus/../secret")
        }
    }

    func testRejectsBackslashPath() {
        assertThrows(.invalidInput) {
            try core.resolvePath("/pwa-plus\\..\\secret")
        }
    }

    func testRejectsUnsupportedScheme() {
        assertThrows(.unsupportedScheme("javascript")) {
            try core.resolvePath("javascript:alert(1)")
        }
    }

    func testRejectsNonHTTPSURLOnFixedHost() {
        assertThrows(.unsupportedScheme("http")) {
            try core.resolvePath("http://virgosoy.github.io/pwa-plus/a")
        }
    }

    // MARK: - Relative path for display and recent visits

    func testRelativePathStripsOrigin() throws {
        let url = try XCTUnwrap(URL(string: "https://virgosoy.github.io/pwa-plus/a/"))

        XCTAssertEqual(core.relativePath(for: url), "/pwa-plus/a/")
    }

    func testRelativePathKeepsQueryAndFragment() throws {
        let url = try XCTUnwrap(URL(string: "https://virgosoy.github.io/pwa-plus/a?tab=one#top"))

        XCTAssertEqual(core.relativePath(for: url), "/pwa-plus/a?tab=one#top")
    }

    func testRelativePathKeepsPercentEncoding() throws {
        let url = try XCTUnwrap(URL(string: "https://virgosoy.github.io/pwa-plus/a%20b"))

        XCTAssertEqual(core.relativePath(for: url), "/pwa-plus/a%20b")
    }

    func testRelativePathForHostRootIsSlash() throws {
        let url = try XCTUnwrap(URL(string: "https://virgosoy.github.io"))

        XCTAssertEqual(core.relativePath(for: url), "/")
    }

    // MARK: - Navigation policy

    func testAllowsURLOnFixedHost() throws {
        let url = try XCTUnwrap(URL(string: "https://virgosoy.github.io/pwa-plus/b/"))

        XCTAssertTrue(core.isOnFixedHost(url))
    }

    func testRejectsExternalURLForNavigation() throws {
        let url = try XCTUnwrap(URL(string: "https://example.com/"))

        XCTAssertFalse(core.isOnFixedHost(url))
    }

    func testRejectsNonHTTPSURLForNavigation() throws {
        let url = try XCTUnwrap(URL(string: "http://virgosoy.github.io/pwa-plus/a"))

        XCTAssertFalse(core.isOnFixedHost(url))
    }

    // MARK: - Helpers

    private func assertThrows(
        _ expected: PathError,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ body: () throws -> URL
    ) {
        XCTAssertThrowsError(try body(), file: file, line: line) { error in
            XCTAssertEqual(error as? PathError, expected, file: file, line: line)
        }
    }
}
