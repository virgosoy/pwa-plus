import Combine
import Foundation
import WebKit

/// Imperative actions on one instance's `WKWebView`. Each running instance
/// owns a separate controller, attached by `InstanceWebViewManager` when the
/// instance's WebView is created and detached when it is destroyed.
final class ShellWebController: ObservableObject {
    /// Mirrors `WKWebView.canGoBack` so the back button can be disabled when
    /// there is nowhere to go.
    @Published private(set) var canGoBack = false
    /// Mirrors `WKWebView.canGoForward` for the forward button.
    @Published private(set) var canGoForward = false
    /// True while a web view is attached. The storage sheet disables its
    /// 「重新加载当前页」 button when there is nothing to reload.
    @Published private(set) var canReload = false

    private weak var webView: WKWebView?
    private var canGoBackObservation: NSKeyValueObservation?
    private var canGoForwardObservation: NSKeyValueObservation?

    func attach(_ webView: WKWebView) {
        self.webView = webView
        canReload = true
        canGoBackObservation = observe(webView, \.canGoBack) { [weak self] in
            self?.canGoBack = $0
        }
        canGoForwardObservation = observe(webView, \.canGoForward) { [weak self] in
            self?.canGoForward = $0
        }
    }

    /// Called when the web view leaves the hierarchy. The controller only
    /// keeps a weak reference, so clearing it here keeps `canReload` honest
    /// instead of leaving the sheet's reload button enabled with no target.
    func detach(_ webView: WKWebView) {
        guard self.webView === webView else { return }
        self.webView = nil
        canGoBackObservation = nil
        canGoForwardObservation = nil
        canReload = false
        canGoBack = false
        canGoForward = false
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

    /// Dismiss the page keyboard, e.g. before full-screen shell UI covers it.
    func endEditing() {
        webView?.endEditing(true)
    }

    /// Presents the system find-in-page panel (ticket 11). The panel is
    /// keyboard-attached; WebKit dismisses it automatically on main-frame
    /// loads. `findInteraction` is nil until the web view is in a window and
    /// `isFindInteractionEnabled` is set, so no-op instead of crashing.
    func presentFind() {
        guard let webView, let findInteraction = webView.findInteraction else { return }
        // The panel requires the web view to be first responder.
        webView.becomeFirstResponder()
        findInteraction.presentFindNavigator(showingReplace: false)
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
