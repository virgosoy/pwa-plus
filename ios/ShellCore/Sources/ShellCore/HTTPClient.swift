import Foundation

/// A single HTTP request the bridge asks native code to perform.
/// Bodies are plain text (binary payloads are out of scope for v1).
public struct HTTPRequest: Equatable {
    /// The only methods the bridge supports.
    public enum Method: String, Equatable {
        case get = "GET"
        case post = "POST"
    }

    public let method: Method
    public let url: URL
    public let headers: [String: String]
    public let body: String?
    /// Request timeout in seconds.
    public let timeout: TimeInterval

    public init(
        method: Method,
        url: URL,
        headers: [String: String] = [:],
        body: String? = nil,
        timeout: TimeInterval
    ) {
        self.method = method
        self.url = url
        self.headers = headers
        self.body = body
        self.timeout = timeout
    }
}

/// A completed HTTP response as seen by the sub-app.
public struct HTTPResponse: Equatable {
    public let status: Int
    public let headers: [String: String]
    public let body: String

    public init(status: Int, headers: [String: String], body: String) {
        self.status = status
        self.headers = headers
        self.body = body
    }
}

/// Performs `http_request` on behalf of the sub-app. Injected so `ShellCore`
/// stays free of URLSession and dispatch is testable with a fake.
///
/// Implementations must not forward or persist cookies: the bridge sends only
/// the headers the sub-app provided (ADR-0002).
public protocol HTTPClient {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}
