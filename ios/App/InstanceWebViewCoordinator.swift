import Foundation
import ShellCore
import WebKit

/// Navigation lifecycle event bound to the instance whose WebView produced it.
struct ShellWebNavigationEvent {
    enum Kind {
        case didStart(URL?)
        case didFinish(URL, String?)
        case didFail(URL?, Error)
    }

    let instanceID: UUID
    let kind: Kind
}

/// Per-instance navigation delegate and bridge coordinator. Every running
/// instance gets its own coordinator (and therefore its own bridge core,
/// navigation policy, and script-message handler).
final class InstanceWebViewCoordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandlerWithReply {
    /// The script-message handler sub-apps call via
    /// `window.webkit.messageHandlers.native.postMessage(...)`.
    static let bridgeName = "native"

    let instanceID: UUID
    var onEvent: ((ShellWebNavigationEvent) -> Void)?

    private let core = ShellCore(
        linkOpener: SafariExternalLinkOpener(),
        httpClient: URLSessionHTTPClient()
    )
    /// Requested main-frame URL for the navigation in flight. `webView.url` is
    /// still the previous page (or nil) during didStart/didFail.
    private var pendingNavigationURL: URL?

    init(instanceID: UUID) {
        self.instanceID = instanceID
    }

    /// Handles `{ action, payload }` messages and resolves/rejects the
    /// sub-app's Promise with the result or error message.
    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping (Any?, String?) -> Void
    ) {
        guard message.name == Self.bridgeName else {
            replyHandler(nil, "Unknown message handler: \(message.name)")
            return
        }
        // Defense in depth: only the fixed host's main frame may call the
        // bridge, even though App-Bound navigation already blocks others.
        guard message.frameInfo.isMainFrame,
              message.frameInfo.securityOrigin.host == ShellCore.fixedHost else {
            replyHandler(nil, "Bridge is only available to main frames on \(ShellCore.fixedHost).")
            return
        }
        let core = self.core
        let body = message.body
        Task { @MainActor in
            do {
                let result = try await core.handle(messageBody: body)
                replyHandler(result.replyValue, nil)
            } catch {
                replyHandler(nil, error.localizedDescription)
            }
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.targetFrame?.isMainFrame ?? true {
            pendingNavigationURL = navigationAction.request.url
        }
        guard let url = navigationAction.request.url,
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            decisionHandler(.allow)
            return
        }
        decisionHandler(core.isOnFixedHost(url) ? .allow : .cancel)
    }

    func webView(
        _ webView: WKWebView,
        didStartProvisionalNavigation navigation: WKNavigation!
    ) {
        report(.didStart(pendingNavigationURL ?? webView.url))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let url = webView.url else { return }
        report(.didFinish(url, webView.title))
        pendingNavigationURL = nil
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        reportFailure(webView, error: error)
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        reportFailure(webView, error: error)
    }

    private func reportFailure(_ webView: WKWebView, error: Error) {
        report(.didFail(pendingNavigationURL ?? webView.url, error))
        pendingNavigationURL = nil
    }

    private func report(_ kind: ShellWebNavigationEvent.Kind) {
        onEvent?(ShellWebNavigationEvent(instanceID: instanceID, kind: kind))
    }
}

private extension BridgeResult {
    /// JSON-safe value the sub-app's Promise resolves with.
    var replyValue: Any {
        switch self {
        case .ok:
            return ["ok": true]
        case .response(let response):
            return [
                "status": response.status,
                "headers": response.headers,
                "body": response.body,
            ]
        }
    }
}
