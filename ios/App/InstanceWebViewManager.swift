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
    /// In-memory switcher screenshots keyed by instance id.
    let previews = InstancePreviewStore()
    @Published private(set) var visibleInstanceID: UUID?

    /// Navigation events from any instance, bound to the instance id.
    var onNavigationEvent: ((ShellWebNavigationEvent) -> Void)?

    private let core = ShellCore()
    private var entries: [UUID: Entry] = [:]
    /// Latest capture request generation per instance, so a superseded
    /// capture's completion does not act on deferred eviction removal.
    private var latestCaptureGenerations: [UUID: Int] = [:]
    /// Latest page-state capture/restore generation per instance, so a stale
    /// completion cannot dismiss or raise the keyboard after a newer state
    /// operation on the same WebView.
    private var latestPageStateGenerations: [UUID: Int] = [:]
    /// Evicted instances whose WebView must stay alive until their capture lands.
    private var removalsWaitingForCapture: Set<UUID> = []
    /// Invalidates an in-flight `show` when a newer show request arrives before
    /// the previous page's state capture completes.
    private var pendingShowGeneration = 0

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
        if entries[instanceID] != nil {
            // A revived evicted card whose deferred capture is still in flight
            // must get a fresh WebView that reloads, not the retiring one.
            guard removalsWaitingForCapture.remove(instanceID) != nil else { return true }
            remove(instanceID)
        }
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
    /// Leaving the previously visible instance records its scroll/focus state
    /// and captures its preview first. Showing a running instance restores
    /// its scroll position and, when `restoreInputFocus` is true, the focus
    /// element marked when it was left.
    func show(_ instanceID: UUID, restoreInputFocus: Bool) {
        guard entries[instanceID] != nil else { return }
        pendingShowGeneration += 1
        let generation = pendingShowGeneration
        if visibleInstanceID == instanceID {
            applyVisibility()
            restorePageState(for: instanceID, restoreInputFocus: restoreInputFocus)
            return
        }
        guard let previous = visibleInstanceID else {
            applyShow(instanceID, restoreInputFocus: restoreInputFocus)
            return
        }
        // Record the leaving page's state before hiding it, so the focused
        // element and scroll position are read while the page is still shown.
        capturePageState(for: previous) { [weak self] in
            guard let self,
                  self.pendingShowGeneration == generation,
                  self.entries[instanceID] != nil else { return }
            self.applyShow(instanceID, restoreInputFocus: restoreInputFocus)
        }
        captureSnapshot(for: previous)
    }

    private func applyShow(_ instanceID: UUID, restoreInputFocus: Bool) {
        visibleInstanceID = instanceID
        applyVisibility()
        restorePageState(for: instanceID, restoreInputFocus: restoreInputFocus)
    }

    /// Refresh the visible instance's preview when the switcher opens. The
    /// capture is asynchronous and non-blocking; `previews` publishes when
    /// it lands.
    func refreshVisibleSnapshot() {
        guard let id = visibleInstanceID else { return }
        captureSnapshot(for: id)
    }

    /// Bind whether captured snapshots are also written to the shell sandbox,
    /// following 「重启后保留切换器截图」.
    func configureScreenshotPersistence(isEnabled: @escaping () -> Bool) {
        previews.configurePersistence(isEnabled: isEnabled)
    }

    /// Load saved screenshots for restored placeholder cards at launch.
    func loadSavedPreviews(for instanceIDs: [UUID]) {
        previews.loadSavedImages(for: instanceIDs)
    }

    /// Drop previews that were loaded from disk after saved screenshots were
    /// cleared or the retention setting was turned off.
    func purgeSavedPreviews() {
        previews.purgeSavedImages()
    }

    /// Record the visible page's scroll position and focused-element marker,
    /// then dismiss its keyboard. Called before shell UI covers the page so
    /// switching back can restore scroll and input focus.
    func recordPageStateAndDismissKeyboard() {
        guard let id = visibleInstanceID else { return }
        capturePageState(for: id)
    }

    /// LRU eviction: keep the card's last screenshot, then tear down its
    /// WebView. The visible page is captured first so the retained preview is
    /// current and the WebView stays alive until the capture lands.
    func evict(_ instanceID: UUID) {
        guard entries[instanceID] != nil else { return }
        // Keep the latest known preview on disk when retention is on; a fresh
        // capture below overwrites it if it succeeds.
        previews.persistCurrentImage(for: instanceID)
        if visibleInstanceID == instanceID {
            removalsWaitingForCapture.insert(instanceID)
            captureSnapshot(for: instanceID)
        } else {
            remove(instanceID)
        }
    }

    /// Close a card: destroy its WebView and release its in-memory screenshot.
    /// Unlike eviction, a closed card keeps neither WebView nor preview.
    func close(_ instanceID: UUID) {
        previews.remove(instanceID)
        remove(instanceID)
    }

    /// Destroy an instance's WebView and detach its controller. Hidden
    /// WebViews are only removed here, when the instance no longer runs.
    /// Stored previews are managed separately (`evict` keeps them, `close`
    /// releases them).
    func remove(_ instanceID: UUID) {
        removalsWaitingForCapture.remove(instanceID)
        latestCaptureGenerations.removeValue(forKey: instanceID)
        latestPageStateGenerations.removeValue(forKey: instanceID)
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

    /// Record scroll position and the focused element's marker through JS,
    /// then dismiss the keyboard. The script marks and blurs the focused
    /// element before native `endEditing` runs, so the marker is kept even if
    /// dismissing the keyboard clears DOM focus.
    private func capturePageState(for instanceID: UUID, completion: (() -> Void)? = nil) {
        guard let entry = entries[instanceID] else {
            completion?()
            return
        }
        let generation = nextPageStateGeneration(for: instanceID)
        entry.webView.evaluateJavaScript(InstancePageStateScript.capture()) { [weak self, weak entry] _, _ in
            guard let self else { return }
            if self.latestPageStateGenerations[instanceID] == generation {
                entry?.webView.endEditing(true)
            }
            completion?()
        }
    }

    /// Restore the recorded scroll position (always) and the focused element
    /// (only when `restoreInputFocus` is true). The setting is read at restore
    /// time, so changing it takes effect on the next switch back.
    private func restorePageState(for instanceID: UUID, restoreInputFocus: Bool) {
        guard let entry = entries[instanceID] else { return }
        let generation = nextPageStateGeneration(for: instanceID)
        let script = InstancePageStateScript.restore(restoreInputFocus: restoreInputFocus)
        entry.webView.evaluateJavaScript(script) { [weak self, weak entry] result, _ in
            guard let self, let entry,
                  self.latestPageStateGenerations[instanceID] == generation,
                  self.visibleInstanceID == instanceID,
                  self.entries[instanceID]?.webView === entry.webView,
                  restoreInputFocus,
                  (result as? Bool) == true else { return }
            entry.webView.becomeFirstResponder()
        }
    }

    private func nextPageStateGeneration(for instanceID: UUID) -> Int {
        let generation = (latestPageStateGenerations[instanceID] ?? 0) + 1
        latestPageStateGenerations[instanceID] = generation
        return generation
    }

    private func captureSnapshot(for instanceID: UUID) {
        guard let entry = entries[instanceID] else { return }
        let generation = (latestCaptureGenerations[instanceID] ?? 0) + 1
        latestCaptureGenerations[instanceID] = generation
        previews.captureSnapshot(of: entry.webView, for: instanceID) { [weak self] in
            guard let self,
                  self.latestCaptureGenerations[instanceID] == generation else { return }
            if self.removalsWaitingForCapture.remove(instanceID) != nil {
                self.remove(instanceID)
            }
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
