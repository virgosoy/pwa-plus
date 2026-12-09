import Foundation

/// Errors returned by `ShellCore.resolvePath`.
public enum PathError: Error, Equatable, LocalizedError {
    /// The user submitted an empty (or whitespace-only) path.
    case emptyInput
    /// The input points at a host other than the fixed host.
    case externalHost(String)
    /// The input uses a scheme other than HTTPS.
    case unsupportedScheme(String)
    /// The input contains `.` or `..` path segments.
    case pathTraversal
    /// The input cannot be turned into a valid fixed-host URL.
    case invalidInput

    public var errorDescription: String? {
        switch self {
        case .emptyInput:
            return "请输入相对路径，例如 /pwa-plus/a"
        case .externalHost(let host):
            return "只允许打开固定宿主 \(ShellCore.fixedHost)，不能打开 \(host)"
        case .unsupportedScheme(let scheme):
            return "只支持 HTTPS 地址，不支持 \(scheme)"
        case .pathTraversal:
            return "路径中不能包含 . 或 .. 段"
        case .invalidInput:
            return "路径格式无效"
        }
    }
}

/// Pure Swift shell logic: path resolution and (later) bridge dispatch.
/// Deliberately free of WebKit/UIKit so it can be tested without a simulator.
public struct ShellCore {
    /// The only host the shell is allowed to load (ADR-0001).
    /// Must match `WKAppBoundDomains` in `ios/project.yml`.
    public static let fixedHost = "virgosoy.github.io"

    /// Native adapter for the `open_external_link` capability, or `nil` for a
    /// path-resolution-only core.
    let linkOpener: ExternalLinkOpening?

    /// Native adapter for the `http_request` capability, or `nil` when the
    /// core runs without networking (path resolution, tests of other actions).
    let httpClient: HTTPClient?

    public init(
        linkOpener: ExternalLinkOpening? = nil,
        httpClient: HTTPClient? = nil
    ) {
        self.linkOpener = linkOpener
        self.httpClient = httpClient
    }

    /// Resolve user input (a relative path, possibly with query/fragment) to a
    /// URL on the fixed host. Absolute URLs are accepted only when they already
    /// point at the fixed host over HTTPS.
    public func resolvePath(_ input: String) throws -> URL {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw PathError.emptyInput }
        guard !trimmed.contains("\\") else { throw PathError.invalidInput }
        guard !trimmed.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7F }) else {
            throw PathError.invalidInput
        }
        guard let components = URLComponents(string: trimmed) else { throw PathError.invalidInput }

        if components.scheme != nil {
            let scheme = components.scheme ?? ""
            guard scheme.lowercased() == "https" else { throw PathError.unsupportedScheme(scheme) }
            guard let host = components.host, !host.isEmpty else { throw PathError.invalidInput }
            guard host.lowercased() == Self.fixedHost else { throw PathError.externalHost(host) }
            guard components.user == nil, components.password == nil else { throw PathError.invalidInput }
            guard components.port == nil || components.port == 443 else { throw PathError.invalidInput }
        } else if let host = components.host {
            // Protocol-relative URL such as `//example.com/path`.
            guard host.lowercased() == Self.fixedHost else { throw PathError.externalHost(host) }
        }

        let path = components.percentEncodedPath
        let normalizedPath = path.hasPrefix("/") ? path : "/" + path
        try validate(path: normalizedPath)

        var target = URLComponents()
        target.scheme = "https"
        target.host = Self.fixedHost
        target.percentEncodedPath = normalizedPath
        target.percentEncodedQuery = components.percentEncodedQuery
        target.percentEncodedFragment = components.percentEncodedFragment

        guard let url = target.url,
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == Self.fixedHost else {
            throw PathError.invalidInput
        }
        return url
    }

    /// Whether a URL may be navigated inside the shell: HTTPS on the fixed host.
    public func isOnFixedHost(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host?.lowercased() == Self.fixedHost
    }

    /// The address-bar / recent-visits form of a loaded URL: scheme and host
    /// stripped, path, query and fragment kept exactly as navigated.
    public func relativePath(for url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString
        }
        components.scheme = nil
        components.host = nil
        components.port = nil
        components.user = nil
        components.password = nil
        let relative = components.string ?? url.path
        return relative.isEmpty ? "/" : relative
    }

    /// Reject dot segments, including percent-encoded ones, and escapes that
    /// would change how WebKit splits the path.
    private func validate(path: String) throws {
        for segment in path.split(separator: "/", omittingEmptySubsequences: false) {
            guard let decoded = String(segment).removingPercentEncoding else {
                throw PathError.invalidInput
            }
            let normalized = decoded.lowercased()
            if normalized == "." || normalized == ".." {
                throw PathError.pathTraversal
            }
            if decoded.contains("/") || decoded.contains("\\") {
                throw PathError.invalidInput
            }
        }
    }
}
