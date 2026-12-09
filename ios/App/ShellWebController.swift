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

    private weak var webView: WKWebView?
    private var canGoBackObservation: NSKeyValueObservation?

    func attach(_ webView: WKWebView) {
        self.webView = webView
        canGoBackObservation = webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] webView, _ in
            let canGoBack = webView.canGoBack
            DispatchQueue.main.async { self?.canGoBack = canGoBack }
        }
    }

    func goBack() {
        guard let webView, webView.canGoBack else { return }
        webView.goBack()
    }

    func reload() {
        webView?.reload()
    }
}
