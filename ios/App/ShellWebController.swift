import Combine
import Foundation
import WebKit

/// Imperative actions on the `WKWebView` owned by `ShellWebView`.
/// SwiftUI cannot reach into the representable directly, so `ShellView` holds
/// one controller and the web view attaches itself when it is created.
final class ShellWebController: ObservableObject {
    /// Mirrors `WKWebView.canGoBack` so the back button can be disabled when
    /// there is nowhere to go.
    @Published private(set) var canGoBack = false
    /// Mirrors `WKWebView.canGoForward` for the forward button.
    @Published private(set) var canGoForward = false

    private weak var webView: WKWebView?
    private var canGoBackObservation: NSKeyValueObservation?
    private var canGoForwardObservation: NSKeyValueObservation?

    func attach(_ webView: WKWebView) {
        self.webView = webView
        canGoBackObservation = observe(webView, \.canGoBack) { [weak self] in
            self?.canGoBack = $0
        }
        canGoForwardObservation = observe(webView, \.canGoForward) { [weak self] in
            self?.canGoForward = $0
        }
    }

    func goBack() {
        guard let webView, webView.canGoBack else { return }
        webView.goBack()
    }

    func goForward() {
        guard let webView, webView.canGoForward else { return }
        webView.goForward()
    }

    func reload() {
        webView?.reload()
    }

    /// KVO delivery thread is unspecified; always publish on the main queue.
    private func observe(
        _ webView: WKWebView,
        _ keyPath: KeyPath<WKWebView, Bool>,
        update: @escaping (Bool) -> Void
    ) -> NSKeyValueObservation {
        webView.observe(keyPath, options: [.initial, .new]) { webView, _ in
            let value = webView[keyPath: keyPath]
            DispatchQueue.main.async { update(value) }
        }
    }
}
