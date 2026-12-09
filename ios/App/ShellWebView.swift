import Foundation
import ShellCore
import SwiftUI
import WebKit

/// Thin WKWebView wrapper. Path resolution/validation lives in `ShellCore`;
/// this view only applies the shell configuration and reports navigations.
struct ShellWebView: UIViewRepresentable {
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

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        controller.attach(webView)
        webView.load(URLRequest(url: url))
        context.coordinator.lastLoad = loadRequest
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onNavigate = onNavigate
        guard context.coordinator.lastLoad != loadRequest else { return }
        context.coordinator.lastLoad = loadRequest
        webView.load(URLRequest(url: url))
    }

    func makeCoordinator() -> Coordinator { Coordinator(onNavigate: onNavigate) }

    private var loadRequest: LoadRequest {
        LoadRequest(url: url, token: loadToken)
    }

    struct LoadRequest: Equatable {
        let url: URL
        let token: Int
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var lastLoad: LoadRequest?
        var onNavigate: (URL) -> Void

        init(onNavigate: @escaping (URL) -> Void) {
            self.onNavigate = onNavigate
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
