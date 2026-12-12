import XCTest
@testable import ShellCore

/// `http_request` decodes response bodies using the charset the server
/// declares, falling back to UTF-8. These tests stop at the resolved
/// encoding; decoding bytes is WebKit/Foundation behaviour verified on
/// device.
final class HTTPTextEncodingTests: XCTestCase {
    func testResolvesGB18030FromContentType() {
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "application/javascript; charset=GB18030"),
            .gb18030
        )
    }

    func testResolvesQuotedCharsetWithMixedCaseAndSpaces() {
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "text/html; Charset = \"GBK\""),
            .gb18030
        )
    }

    func testFallsBackToUTF8WhenCharsetIsMissingOrUnknown() {
        XCTAssertEqual(HTTPTextEncoding.resolve(contentType: nil), .utf8)
        XCTAssertEqual(HTTPTextEncoding.resolve(contentType: "application/json"), .utf8)
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "text/plain; charset=shift_jis"),
            .utf8
        )
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "text/plain; charset="),
            .utf8
        )
    }

    func testResolvesGBKAndGB2312AliasesToGB18030() {
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "text/plain; charset=gbk"),
            .gb18030
        )
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "text/plain; charset=GB2312"),
            .gb18030
        )
    }

    func testResolvesBig5() {
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "text/html; charset=Big5"),
            .big5
        )
    }

    func testIgnoresOtherParametersAndSemicolonsInsideQuotes() {
        XCTAssertEqual(
            HTTPTextEncoding.resolve(
                contentType: "text/html; boundary=\"a;b\"; charset=\"Big5\"; q=1"
            ),
            .big5
        )
    }

    func testResolvesExplicitUTF8() {
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "text/html; charset=\"UTF-8\""),
            .utf8
        )
        XCTAssertEqual(
            HTTPTextEncoding.resolve(contentType: "text/html; charset=utf8"),
            .utf8
        )
    }

    func testDisplayNames() {
        XCTAssertEqual(HTTPTextEncoding.utf8.displayName, "UTF-8")
        XCTAssertEqual(HTTPTextEncoding.gb18030.displayName, "GB18030")
        XCTAssertEqual(HTTPTextEncoding.big5.displayName, "Big5")
    }
}
