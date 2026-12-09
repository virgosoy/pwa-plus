import Foundation
import ShellCore

/// Native `http_request` adapter. Uses an ephemeral session with cookie
/// handling disabled, so the bridge never forwards or persists cookies: the
/// sub-app supplies its own auth headers (ADR-0002).
final class URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    deinit {
        session.finishTasksAndInvalidate()
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var urlRequest = URLRequest(url: request.url, timeoutInterval: request.timeout)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.httpShouldHandleCookies = false
        for (field, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: field)
        }
        if let body = request.body {
            urlRequest.httpBody = Data(body.utf8)
        }

        let (data, response) = try await session.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse else {
            throw HTTPClientError.nonHTTPResponse
        }
        // The bridge carries text only (ADR-0002 / spec: binary is out of
        // scope), so reject bytes that are not UTF-8 instead of returning
        // mojibake to the sub-app.
        guard let body = String(data: data, encoding: .utf8) else {
            throw HTTPClientError.unsupportedTextEncoding
        }
        var headers: [String: String] = [:]
        for (field, value) in http.allHeaderFields {
            headers[String(describing: field)] = String(describing: value)
        }
        return HTTPResponse(status: http.statusCode, headers: headers, body: body)
    }
}

private enum HTTPClientError: LocalizedError {
    case nonHTTPResponse
    case unsupportedTextEncoding

    var errorDescription: String? {
        switch self {
        case .nonHTTPResponse:
            return "The response was not HTTP."
        case .unsupportedTextEncoding:
            return "The response body is not UTF-8 text."
        }
    }
}
