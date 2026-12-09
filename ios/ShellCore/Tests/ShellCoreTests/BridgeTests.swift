import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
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

    // MARK: - http_request request construction

    func testHTTPRequestConstructsGET() async throws {
        let response = HTTPResponse(
            status: 200,
            headers: ["Content-Type": "text/plain"],
            body: "hello"
        )
        let client = RecordingHTTPClient(result: .success(response))
        let core = ShellCore(httpClient: client)

        let result = try await core.handle(
            action: "http_request",
            payload: [
                "method": "GET",
                "url": "https://api.example.com/data?x=1",
                "headers": ["Authorization": "Bearer token"],
                "timeout": 15000,
            ]
        )

        XCTAssertEqual(result, .response(response))
        let request = try XCTUnwrap(client.requests.first)
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.url, URL(string: "https://api.example.com/data?x=1"))
        XCTAssertEqual(request.headers, ["Authorization": "Bearer token"])
        XCTAssertNil(request.body)
        XCTAssertEqual(request.timeout, 15)
    }

    func testHTTPRequestConstructsPOSTWithTextBody() async throws {
        let client = RecordingHTTPClient(result: .success(HTTPResponse(status: 201, headers: [:], body: "")))
        let core = ShellCore(httpClient: client)

        _ = try await core.handle(
            action: "http_request",
            payload: [
                "method": "post",
                "url": "https://api.example.com/items",
                "headers": ["Content-Type": "application/json"],
                "body": #"{"name":"x"}"#,
                "timeout": 2500,
            ]
        )

        let request = try XCTUnwrap(client.requests.first)
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.headers, ["Content-Type": "application/json"])
        XCTAssertEqual(request.body, #"{"name":"x"}"#)
        XCTAssertEqual(request.timeout, 2.5)
    }

    func testHTTPRequestDefaultsToGETAndDefaultTimeout() async throws {
        let client = RecordingHTTPClient(result: .success(HTTPResponse(status: 204, headers: [:], body: "")))
        let core = ShellCore(httpClient: client)

        _ = try await core.handle(
            action: "http_request",
            payload: ["url": "https://api.example.com/"]
        )

        let request = try XCTUnwrap(client.requests.first)
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.headers, [:])
        XCTAssertNil(request.body)
        XCTAssertEqual(request.timeout, 30)
    }

    func testHTTPRequestDispatchesFromMessageBody() async throws {
        let client = RecordingHTTPClient(result: .success(HTTPResponse(status: 200, headers: [:], body: "ok")))
        let core = ShellCore(httpClient: client)

        let result = try await core.handle(
            messageBody: [
                "action": "http_request",
                "payload": ["url": "https://api.example.com/"],
            ]
        )

        XCTAssertEqual(result, .response(HTTPResponse(status: 200, headers: [:], body: "ok")))
    }

    // MARK: - http_request payload validation

    func testHTTPRequestRequiresURL() async {
        let core = ShellCore(httpClient: RecordingHTTPClient(result: .success(HTTPResponse(status: 200, headers: [:], body: ""))))

        await assertBridgeThrows(.invalidPayload("http_request requires a string 'url'.")) {
            try await core.handle(action: "http_request", payload: ["method": "GET"])
        }
    }

    func testHTTPRequestRequiresAbsoluteHTTPURL() async {
        let core = ShellCore(httpClient: RecordingHTTPClient(result: .success(HTTPResponse(status: 200, headers: [:], body: ""))))

        await assertBridgeThrows(.invalidPayload("http_request needs an absolute http(s) URL.")) {
            try await core.handle(action: "http_request", payload: ["url": "/relative"])
        }
    }

    func testHTTPRequestRejectsUnsupportedMethod() async {
        let core = ShellCore(httpClient: RecordingHTTPClient(result: .success(HTTPResponse(status: 200, headers: [:], body: ""))))

        await assertBridgeThrows(.invalidPayload("http_request supports only GET and POST.")) {
            try await core.handle(
                action: "http_request",
                payload: ["method": "PUT", "url": "https://api.example.com/"]
            )
        }
    }

    func testHTTPRequestRequiresStringHeaders() async {
        let core = ShellCore(httpClient: RecordingHTTPClient(result: .success(HTTPResponse(status: 200, headers: [:], body: ""))))

        await assertBridgeThrows(.invalidPayload("http_request 'headers' must be a string-to-string object.")) {
            try await core.handle(
                action: "http_request",
                payload: ["url": "https://api.example.com/", "headers": ["X-Count": 1]]
            )
        }
    }

    func testHTTPRequestRequiresStringBody() async {
        let core = ShellCore(httpClient: RecordingHTTPClient(result: .success(HTTPResponse(status: 200, headers: [:], body: ""))))

        await assertBridgeThrows(.invalidPayload("http_request 'body' must be a string.")) {
            try await core.handle(
                action: "http_request",
                payload: ["url": "https://api.example.com/", "body": 42]
            )
        }
    }

    func testHTTPRequestRequiresPositiveNumericTimeout() async {
        let core = ShellCore(httpClient: RecordingHTTPClient(result: .success(HTTPResponse(status: 200, headers: [:], body: ""))))

        await assertBridgeThrows(.invalidPayload("http_request 'timeout' must be a positive number of milliseconds.")) {
            try await core.handle(
                action: "http_request",
                payload: ["url": "https://api.example.com/", "timeout": "soon"]
            )
        }
        await assertBridgeThrows(.invalidPayload("http_request 'timeout' must be a positive number of milliseconds.")) {
            try await core.handle(
                action: "http_request",
                payload: ["url": "https://api.example.com/", "timeout": 0]
            )
        }
    }

    // MARK: - http_request failures

    func testHTTPRequestWithoutAdapterReportsCapabilityUnavailable() async {
        let core = ShellCore()

        await assertBridgeThrows(.capabilityUnavailable("http_request")) {
            try await core.handle(action: "http_request", payload: ["url": "https://api.example.com/"])
        }
    }

    func testHTTPRequestResolvesNon2xxResponse() async throws {
        let response = HTTPResponse(status: 404, headers: [:], body: "missing")
        let client = RecordingHTTPClient(result: .success(response))
        let core = ShellCore(httpClient: client)

        let result = try await core.handle(
            action: "http_request",
            payload: ["url": "https://api.example.com/missing"]
        )

        // Any HTTP response resolves; only transport failures/timeouts reject.
        XCTAssertEqual(result, .response(response))
    }

    func testHTTPRequestRejectsWhenClientFails() async {
        let client = RecordingHTTPClient(result: .failure(FakeNetworkError(message: "connection reset")))
        let core = ShellCore(httpClient: client)

        await assertBridgeThrows(.httpRequestFailed("connection reset")) {
            try await core.handle(action: "http_request", payload: ["url": "https://api.example.com/"])
        }
    }

    func testHTTPRequestRejectsOnTimeout() async {
        let timeout = URLError(.timedOut)
        let client = RecordingHTTPClient(result: .failure(timeout))
        let core = ShellCore(httpClient: client)

        await assertBridgeThrows(.httpRequestFailed(timeout.localizedDescription)) {
            try await core.handle(action: "http_request", payload: ["url": "https://api.example.com/"])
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

private final class RecordingHTTPClient: HTTPClient {
    private(set) var requests: [HTTPRequest] = []
    private let result: Result<HTTPResponse, Error>

    init(result: Result<HTTPResponse, Error>) {
        self.result = result
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        requests.append(request)
        return try result.get()
    }
}

private struct FakeNetworkError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}
