import Combine
import Foundation
import ShellCore
import UIKit
import WebKit

/// Hosts all running instances' WKWebViews in one container. Each instance
/// owns its WebView, `ShellWebController`, and navigation/bridge coordinator.
/// Hidden WebViews stay full-size in the container hierarchy; switching only
/// toggles visibility, so pages are never recreated or reloaded.
final class InstanceWebViewManager: ObservableObject {
    private final class Entry {
        let webView: WKWebView
        let controller: ShellWebController
        let coordinator: InstanceWebViewCoordinator

        init(
            webView: WKWebView,
            controller: ShellWebController,
            coordinator: InstanceWebViewCoordinator
        ) {
            self.webView = webView
            self.controller = controller
            self.coordinator = coordinator
        }
    }

    lazy var containerView = ShellWebContainerView()
    @Published private(set) var visibleInstanceID: UUID?

    /// Navigation events from any instance, bound to the instance id.
    var onNavigationEvent: ((ShellWebNavigationEvent) -> Void)?

    private let core = ShellCore()
    private var entries: [UUID: Entry] = [:]

    var visibleController: ShellWebController? {
        guard let id = visibleInstanceID else { return nil }
        return entries[id]?.controller
    }

    /// Create and configure a WebView for an instance and load its effective
    /// path: `lastPath` when it is a valid fixed-host relative path, otherwise
    /// `entryPath`. If a WebView already exists for the id it is reused as-is
    /// — never recreated or reloaded.
    @discardableResult
    func createWebView(instanceID: UUID, entryPath: String, lastPath: String) -> Bool {
        if entries[instanceID] != nil { return true }
        guard let url = resolveLoadURL(entryPath: entryPath, lastPath: lastPath) else {
            return false
        }

        let controller = ShellWebController()
        let coordinator = InstanceWebViewCoordinator(instanceID: instanceID)
        coordinator.onEvent = { [weak self] event in
            self?.onNavigationEvent?(event)
        }

        let configuration = WKWebViewConfiguration()
        // App-Bound Domains: enables Service Worker support on the fixed host
        // and blocks navigation to any other domain (ADR-0001).
        configuration.limitsNavigationsToAppBoundDomains = true
        // Sub-apps share cookies/localStorage (no isolation).
        configuration.websiteDataStore = .default()
        // Request/response bridge (ADR-0002): JS postMessage returns a Promise.
        configuration.userContentController.addScriptMessageHandler(
            coordinator,
            contentWorld: .page,
            name: InstanceWebViewCoordinator.bridgeName
        )

        let webView = WKWebView(frame: containerView.bounds, configuration: configuration)
        webView.isHidden = true
        // System find-in-page (ticket 11). Enable it before the view enters a
        // window so `webView.findInteraction` is available to the magnifier.
        webView.isFindInteractionEnabled = true
        // Let the user swipe down on the page to dismiss the keyboard; the
        // shell chrome is hidden while the keyboard is up (ticket 10).
        webView.scrollView.keyboardDismissMode = .interactive
        webView.navigationDelegate = coordinator
        controller.attach(webView)

        entries[instanceID] = Entry(
            webView: webView,
            controller: controller,
            coordinator: coordinator
        )
        containerView.addSubview(webView)
        applyVisibility()
        webView.load(URLRequest(url: url))
        return true
    }

    /// Show one running instance. Only visibility changes; the WebView stays
    /// in the container hierarchy at full size and the page is not reloaded.
    func show(_ instanceID: UUID) {
        guard entries[instanceID] != nil else { return }
        if visibleInstanceID != instanceID {
            visibleInstanceID = instanceID
        }
        applyVisibility()
    }

    /// Load a new fixed-host URL into an existing instance's WebView.
    func load(url: URL, for instanceID: UUID) {
        guard let entry = entries[instanceID], core.isOnFixedHost(url) else { return }
        entry.webView.load(URLRequest(url: url))
    }

    /// Destroy an instance's WebView and detach its controller. Hidden
    /// WebViews are only removed here, when the instance no longer runs.
    func remove(_ instanceID: UUID) {
        guard let entry = entries.removeValue(forKey: instanceID) else { return }
        entry.coordinator.onEvent = nil
        entry.webView.stopLoading()
        entry.webView.navigationDelegate = nil
        entry.webView.configuration.userContentController.removeScriptMessageHandler(
            forName: InstanceWebViewCoordinator.bridgeName,
            contentWorld: .page
        )
        entry.controller.detach(entry.webView)
        entry.webView.removeFromSuperview()
        if visibleInstanceID == instanceID {
            visibleInstanceID = nil
        }
    }

    private func applyVisibility() {
        for (id, entry) in entries {
            entry.webView.isHidden = id != visibleInstanceID
        }
        if let visibleInstanceID, let entry = entries[visibleInstanceID] {
            containerView.bringSubviewToFront(entry.webView)
        }
    }

    private func resolveLoadURL(entryPath: String, lastPath: String) -> URL? {
        for candidate in [lastPath, entryPath] {
            if let url = try? core.resolvePath(candidate), core.isOnFixedHost(url) {
                return url
            }
        }
        return nil
    }
}
