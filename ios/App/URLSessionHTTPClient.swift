import CoreFoundation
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
        // scope). Decode with the charset the server declares, falling back
        // to UTF-8, so GB18030/GBK/Big5 sources work instead of rejecting.
        let charset = HTTPTextEncoding.resolve(
            contentType: http.value(forHTTPHeaderField: "Content-Type")
        )
        guard let body = String(data: data, encoding: Self.stringEncoding(for: charset)) else {
            throw HTTPClientError.undecodableText(charset.displayName)
        }
        var headers: [String: String] = [:]
        for (field, value) in http.allHeaderFields {
            headers[String(describing: field)] = String(describing: value)
        }
        return HTTPResponse(status: http.statusCode, headers: headers, body: body)
    }

    /// CoreFoundation carries the Chinese encodings `String.Encoding` does not
    /// expose directly. GBK/GB2312 responses are decoded as GB18030, which is
    /// a superset.
    private static func stringEncoding(for charset: HTTPTextEncoding) -> String.Encoding {
        switch charset {
        case .utf8:
            return .utf8
        case .gb18030:
            return coreFoundationEncoding(.GB_18030_2000)
        case .big5:
            return coreFoundationEncoding(.big5)
        }
    }

    private static func coreFoundationEncoding(_ encoding: CFStringEncodings) -> String.Encoding {
        String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(
                CFStringEncoding(encoding.rawValue)
            )
        )
    }
}

private enum HTTPClientError: LocalizedError {
    case nonHTTPResponse
    case undecodableText(String)

    var errorDescription: String? {
        switch self {
        case .nonHTTPResponse:
            return "The response was not HTTP."
        case .undecodableText(let charset):
            return "The response body could not be decoded as \(charset)."
        }
    }
}
