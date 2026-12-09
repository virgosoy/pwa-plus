import Foundation

/// The result of a successfully dispatched bridge request, ready to be
/// turned into the reply value the sub-app's Promise resolves with.
public enum BridgeResult: Equatable {
    /// The requested native capability completed.
    case ok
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
        guard let payload = payload as? [String: Any],
              let rawURL = payload["url"] as? String else {
            throw BridgeError.invalidPayload("open_external_link requires a string 'url'.")
        }
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty else {
            throw BridgeError.invalidPayload("open_external_link needs an absolute http(s) URL.")
        }
        guard let linkOpener else {
            throw BridgeError.capabilityUnavailable("open_external_link")
        }
        linkOpener.open(url)
    }
}
