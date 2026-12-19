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
    /// True while the attached web view is loading its main frame. Drives the
    /// page loading progress bar.
    @Published private(set) var isLoading = false
    /// Mirrors `WKWebView.estimatedProgress` (0...1) for the current load.
    @Published private(set) var estimatedProgress: Double = 0

    private weak var webView: WKWebView?
    private var canGoBackObservation: NSKeyValueObservation?
    private var canGoForwardObservation: NSKeyValueObservation?
    private var isLoadingObservation: NSKeyValueObservation?
    private var estimatedProgressObservation: NSKeyValueObservation?

    func attach(_ webView: WKWebView) {
        self.webView = webView
        canReload = true
        canGoBackObservation = observe(webView, \.canGoBack) { [weak self] in
            self?.canGoBack = $0
        }
        canGoForwardObservation = observe(webView, \.canGoForward) { [weak self] in
            self?.canGoForward = $0
        }
        isLoadingObservation = observeLoadState(webView, \.isLoading)
        estimatedProgressObservation = observeLoadState(webView, \.estimatedProgress)
    }

    /// Called when the web view leaves the hierarchy. The controller only
    /// keeps a weak reference, so clearing it here keeps `canReload` honest
    /// instead of leaving the sheet's reload button enabled with no target.
    func detach(_ webView: WKWebView) {
        guard self.webView === webView else { return }
        self.webView = nil
        canGoBackObservation = nil
        canGoForwardObservation = nil
        isLoadingObservation = nil
        estimatedProgressObservation = nil
        canReload = false
        canGoBack = false
        canGoForward = false
        isLoading = false
        estimatedProgress = 0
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
    private func observe<Value>(
        _ webView: WKWebView,
        _ keyPath: KeyPath<WKWebView, Value>,
        update: @escaping (Value) -> Void
    ) -> NSKeyValueObservation {
        webView.observe(keyPath, options: [.initial, .new]) { webView, _ in
            let value = webView[keyPath: keyPath]
            DispatchQueue.main.async { update(value) }
        }
    }

    /// Publish `isLoading` and `estimatedProgress` together from the web
    /// view's state when the main-queue block runs, so a completion
    /// (`isLoading` flipping to `false`) always carries the final progress
    /// in the same update even if the two KVO notifications arrive apart.
    private func observeLoadState<Value>(
        _ webView: WKWebView,
        _ keyPath: KeyPath<WKWebView, Value>
    ) -> NSKeyValueObservation {
        webView.observe(keyPath, options: [.initial, .new]) { [weak self, weak webView] _, _ in
            DispatchQueue.main.async {
                guard let self, let webView, self.webView === webView else { return }
                let loading = webView.isLoading
                let progress = webView.estimatedProgress
                if self.isLoading != loading { self.isLoading = loading }
                if self.estimatedProgress != progress { self.estimatedProgress = progress }
            }
        }
    }
}
