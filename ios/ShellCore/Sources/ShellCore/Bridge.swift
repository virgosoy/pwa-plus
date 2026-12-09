import Foundation

private let timeoutValidationMessage = "http_request 'timeout' must be a positive number of milliseconds."

/// The result of a successfully dispatched bridge request, ready to be
/// turned into the reply value the sub-app's Promise resolves with.
public enum BridgeResult: Equatable {
    /// The requested native capability completed.
    case ok
    /// `http_request` completed; the sub-app receives status/headers/body.
    case response(HTTPResponse)
}

/// Errors surfaced to the sub-app as a rejected bridge Promise.
public enum BridgeError: Error, Equatable, LocalizedError {
    /// The message body was not `{ action: String, payload?: Any }`.
    case invalidMessage
    /// The requested capability is not part of this shell's bridge.
    case unknownAction(String)
    /// The capability exists but the request payload was malformed.
    case invalidPayload(String)
    /// The core was built without the native adapter the capability needs.
    case capabilityUnavailable(String)
    /// The HTTP request failed, timed out, or returned no HTTP response.
    case httpRequestFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidMessage:
            return "Bridge message must be an object with a string 'action'."
        case .unknownAction(let action):
            return "Unknown bridge action: \(action)"
        case .invalidPayload(let detail):
            return "Invalid bridge payload: \(detail)"
        case .capabilityUnavailable(let action):
            return "Bridge capability is unavailable: \(action)"
        case .httpRequestFailed(let detail):
            return "HTTP request failed: \(detail)"
        }
    }
}

/// Opens a URL outside the shell (Safari for http/https). Injected so
/// `ShellCore` stays free of UIKit and dispatch is testable with a fake.
public protocol ExternalLinkOpening {
    func open(_ url: URL)
}

extension ShellCore {
    /// Dispatch a bridge request by action name. `payload` is the
    /// JSON-decoded `payload` value from the sub-app.
    public func handle(action: String, payload: Any?) async throws -> BridgeResult {
        switch action {
        case "open_external_link":
            try openExternalLink(payload)
            return .ok
        case "http_request":
            return .response(try await httpRequest(payload))
        default:
            throw BridgeError.unknownAction(action)
        }
    }

    /// Parse a raw message body (`{ action, payload }`) and dispatch it.
    public func handle(messageBody: Any) async throws -> BridgeResult {
        guard let body = messageBody as? [String: Any],
              let action = body["action"] as? String else {
            throw BridgeError.invalidMessage
        }
        return try await handle(action: action, payload: body["payload"])
    }

    private func openExternalLink(_ payload: Any?) throws {
        let url = try payloadWithURL(payload, action: "open_external_link").url
        guard let linkOpener else {
            throw BridgeError.capabilityUnavailable("open_external_link")
        }
        linkOpener.open(url)
    }

    /// Capability default when the sub-app omits `timeout` (30 seconds).
    private static let defaultHTTPTimeout: TimeInterval = 30

    private func httpRequest(_ payload: Any?) async throws -> HTTPResponse {
        let (payload, url) = try payloadWithURL(payload, action: "http_request")
        let method = try httpMethod(payload["method"])
        let headers = try httpHeaders(payload["headers"])
        let body = try httpBody(payload["body"])
        let timeout = try httpTimeout(payload["timeout"])

        // Validate the payload before checking the adapter so malformed input
        // is reported the same way regardless of how the core was built.
        guard let httpClient else {
            throw BridgeError.capabilityUnavailable("http_request")
        }
        do {
            return try await httpClient.send(
                HTTPRequest(method: method, url: url, headers: headers, body: body, timeout: timeout)
            )
        } catch {
            throw BridgeError.httpRequestFailed(error.localizedDescription)
        }
    }

    /// Payload plus validated URL, shared by the URL-taking capabilities.
    private func payloadWithURL(
        _ payload: Any?,
        action: String
    ) throws -> (payload: [String: Any], url: URL) {
        guard let payload = payload as? [String: Any] else {
            throw BridgeError.invalidPayload("\(action) requires an object payload.")
        }
        guard let rawURL = payload["url"] as? String else {
            throw BridgeError.invalidPayload("\(action) requires a string 'url'.")
        }
        return (payload, try absoluteHTTPURL(rawURL, action: action))
    }

    /// Parse and validate an absolute http(s) URL shared by the URL-taking
    /// capabilities.
    private func absoluteHTTPURL(_ rawURL: String, action: String) throws -> URL {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty else {
            throw BridgeError.invalidPayload("\(action) needs an absolute http(s) URL.")
        }
        return url
    }

    private func httpMethod(_ value: Any?) throws -> HTTPRequest.Method {
        guard let value, !(value is NSNull) else { return .get }
        guard let raw = value as? String else {
            throw BridgeError.invalidPayload("http_request 'method' must be a string.")
        }
        switch raw.uppercased() {
        case "GET":
            return .get
        case "POST":
            return .post
        default:
            throw BridgeError.invalidPayload("http_request supports only GET and POST.")
        }
    }

    private func httpHeaders(_ value: Any?) throws -> [String: String] {
        guard let value, !(value is NSNull) else { return [:] }
        guard let headers = value as? [String: String] else {
            throw BridgeError.invalidPayload("http_request 'headers' must be a string-to-string object.")
        }
        return headers
    }

    private func httpBody(_ value: Any?) throws -> String? {
        guard let value, !(value is NSNull) else { return nil }
        guard let body = value as? String else {
            throw BridgeError.invalidPayload("http_request 'body' must be a string.")
        }
        return body
    }

    private func httpTimeout(_ value: Any?) throws -> TimeInterval {
        guard let value, !(value is NSNull) else { return Self.defaultHTTPTimeout }
        let milliseconds: Double
        switch value {
        case is Bool:
            throw BridgeError.invalidPayload(timeoutValidationMessage)
        case let value as Double:
            milliseconds = value
        case let value as Int:
            milliseconds = Double(value)
        case let value as NSNumber:
            milliseconds = value.doubleValue
        default:
            throw BridgeError.invalidPayload(timeoutValidationMessage)
        }
        guard milliseconds.isFinite, milliseconds > 0 else {
            throw BridgeError.invalidPayload(timeoutValidationMessage)
        }
        return milliseconds / 1000
    }
}
