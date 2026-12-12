import Foundation
import ShellCore
import SwiftUI
import WebKit

/// Thin WKWebView wrapper. Path resolution/validation lives in `ShellCore`;
/// this view only applies the shell configuration and reports navigations.
struct ShellWebView: UIViewRepresentable {
    /// The script-message handler sub-apps call via
    /// `window.webkit.messageHandlers.native.postMessage(...)`.
    static let bridgeName = "native"

    let url: URL
    /// Bumped by the address bar so re-opening the last loaded URL still
    /// triggers a navigation after the page itself navigated elsewhere.
    let loadToken: Int
    /// Back/reload entry point owned by `ShellView`.
    let controller: ShellWebController
    let onNavigate: (URL) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // App-Bound Domains: enables Service Worker support on the fixed host
        // and blocks navigation to any other domain (ADR-0001).
        configuration.limitsNavigationsToAppBoundDomains = true
        // Sub-apps share cookies/localStorage (no isolation).
        configuration.websiteDataStore = .default()
        // Request/response bridge (ADR-0002): JS postMessage returns a Promise.
        configuration.userContentController.addScriptMessageHandler(
            context.coordinator,
            contentWorld: .page,
            name: Self.bridgeName
        )

        let webView = WKWebView(frame: .zero, configuration: configuration)
        // System find-in-page (ticket 11). Enable it before the view enters a
        // window so `webView.findInteraction` is available to the magnifier.
        webView.isFindInteractionEnabled = true
        // Let the user swipe down on the page to dismiss the keyboard; the
        // shell chrome is hidden while the keyboard is up (ticket 10).
        webView.scrollView.keyboardDismissMode = .interactive
        webView.navigationDelegate = context.coordinator
        controller.attach(webView)
        webView.load(URLRequest(url: url))
        context.coordinator.lastLoad = loadRequest
        return webView
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(
            forName: bridgeName,
            contentWorld: .page
        )
        coordinator.controller.detach(uiView)
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onNavigate = onNavigate
        guard context.coordinator.lastLoad != loadRequest else { return }
        context.coordinator.lastLoad = loadRequest
        webView.load(URLRequest(url: url))
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller, onNavigate: onNavigate)
    }

    private var loadRequest: LoadRequest {
        LoadRequest(url: url, token: loadToken)
    }

    struct LoadRequest: Equatable {
        let url: URL
        let token: Int
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandlerWithReply {
        var lastLoad: LoadRequest?
        var onNavigate: (URL) -> Void
        let controller: ShellWebController
        private let core = ShellCore(
            linkOpener: SafariExternalLinkOpener(),
            httpClient: URLSessionHTTPClient()
        )

        init(controller: ShellWebController, onNavigate: @escaping (URL) -> Void) {
            self.controller = controller
            self.onNavigate = onNavigate
        }

        /// Handles `{ action, payload }` messages and resolves/rejects the
        /// sub-app's Promise with the result or error message.
        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage,
            replyHandler: @escaping (Any?, String?) -> Void
        ) {
            guard message.name == ShellWebView.bridgeName else {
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
            guard let url = navigationAction.request.url,
                  let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https" else {
                decisionHandler(.allow)
                return
            }
            decisionHandler(ShellCore().isOnFixedHost(url) ? .allow : .cancel)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard let url = webView.url else { return }
            onNavigate(url)
        }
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
