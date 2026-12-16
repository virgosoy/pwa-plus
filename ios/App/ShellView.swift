import Combine
import Foundation
import ShellCore
import SwiftUI
import UIKit

struct ShellView: View {
    /// The default sub-app opened on launch. `web/a/` is published by the
    /// deploy-pages workflow at this path.
    private static let defaultPath = "/pwa-plus/a/"
    private static let core = ShellCore()

    @StateObject private var webViewManager = InstanceWebViewManager()
    @StateObject private var sessionModel = InstanceSessionModel()
    /// Used by the storage sheet when no instance is visible, so the sheet
    /// still renders with its reload button disabled.
    @StateObject private var detachedController = ShellWebController()
    @StateObject private var recentVisits = RecentVisitsModel()
    @State private var didConfigureSession = false
    @State private var pathInput: String
    @State private var errorMessage: String?
    @State private var showingStorageSheet = false
    @State private var showingSwitcher = false
    @FocusState private var addressBarFocused: Bool
    @State private var keyboardVisible = false
    /// Bumped when a navigation dismisses the address bar, so a keyboard-show
    /// notification still in flight cannot hide the chrome.
    @State private var keyboardShowEpoch = 0

    /// Seam for ticket 06's running-instance chooser panel: the address bar
    /// hands it the matching running instances, and the panel dispatches
    /// select / new / cancel without changing state. Absent until then, a
    /// submitted path with running instances leaves the session unchanged.
    private let onChooseRunningInstances: (([Instance]) -> Void)?

    init(onChooseRunningInstances: (([Instance]) -> Void)? = nil) {
        self.onChooseRunningInstances = onChooseRunningInstances
        _pathInput = State(initialValue: Self.defaultPath)
    }

    var body: some View {
        VStack(spacing: 0) {
            if !hidesChrome {
                HStack(spacing: 8) {
                    TextField("相对路径，如 /pwa-plus/a", text: $pathInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.go)
                        .textFieldStyle(.roundedBorder)
                        .focused($addressBarFocused)
                        .onSubmit(submitPath)

                    Button("打开", action: submitPath)
                        .buttonStyle(.borderedProminent)

                    Button(action: presentStorageSheet) {
                        Image(systemName: "gearshape")
                            .font(.title3)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("存储与清理")
                }
                .padding(8)

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }

                if !recentVisits.paths.isEmpty {
                    recentVisitsBar
                }

                Divider()
            }

            ShellWebHost(
                manager: webViewManager,
                onNavigationEvent: handleNavigation
            )
        }
        .onAppear(perform: configureSession)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !hidesChrome {
                navigationBar
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notification in
            let endFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
            let visible = (endFrame?.height ?? 0) > 0
            let epoch = keyboardShowEpoch
            // Let SwiftUI apply an address-bar focus change first, so tapping
            // the address bar does not flash the chrome away. Discard the
            // notification if a navigation dismissed the address bar while
            // the keyboard was still animating in.
            DispatchQueue.main.async {
                guard keyboardShowEpoch == epoch else { return }
                setKeyboardVisible(visible)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            setKeyboardVisible(false)
        }
        .sheet(isPresented: $showingStorageSheet) {
            StorageSheet(
                recentVisits: recentVisits,
                webController: webViewManager.visibleController ?? detachedController
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showingSwitcher) {
            SwitcherScreen(
                previews: webViewManager.previews,
                cards: sessionModel.cards,
                currentInstanceID: sessionModel.currentInstanceID,
                onSelect: selectFromSwitcher,
                onClose: closeInstance,
                onDismiss: { showingSwitcher = false }
            )
        }
    }

    /// Give the page the whole screen while the user types in a sub-app.
    /// The address bar keeps the chrome visible so it stays usable.
    private var hidesChrome: Bool {
        keyboardVisible && !addressBarFocused
    }

    private func setKeyboardVisible(_ visible: Bool) {
        guard keyboardVisible != visible else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            keyboardVisible = visible
        }
    }

    /// Recently loaded sub-app paths, newest first. Tapping one switches to
    /// or opens an instance; long-pressing forces a new same-path instance.
    private var recentVisitsBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("最近访问")
                .font(.caption2)
                .foregroundColor(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(recentVisits.paths, id: \.self) { path in
                        Text(path)
                            .font(.footnote)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.secondary.opacity(0.15)))
                            .contentShape(Rectangle())
                            .gesture(
                                LongPressGesture(minimumDuration: 0.5)
                                    .exclusively(before: TapGesture())
                                    .onEnded { value in
                                        switch value {
                                        case .first(true):
                                            forceNewInstance(forPath: path)
                                        case .first(false):
                                            break
                                        case .second:
                                            openFromRecentVisit(path)
                                        }
                                    }
                            )
                            .accessibilityElement(children: .ignore)
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel("打开 \(path)")
                            .accessibilityHint("长按新建实例")
                            .accessibilityAction(.default) {
                                openFromRecentVisit(path)
                            }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    /// Browser-style back/reload controls under the current instance's WebView.
    @ViewBuilder
    private var navigationBar: some View {
        if let controller = webViewManager.visibleController {
            ShellNavigationBar(
                controller: controller,
                onFind: presentFind
            )
        }
    }

    private func submitPath() {
        openFromAddressBar(pathInput)
    }

    /// Opens the system find bar. Drop address-bar focus first so the web view
    /// can become first responder and the keyboard attaches to the find panel.
    private func presentFind() {
        addressBarFocused = false
        webViewManager.visibleController?.presentFind()
    }

    /// Opens the storage sheet. Drop address-bar focus so the keyboard does
    /// not stay up behind it.
    private func presentStorageSheet() {
        addressBarFocused = false
        showingStorageSheet = true
    }

    /// Create and show the default instance once on launch. A restored
    /// placeholder with the same entry path is reused instead of adding a
    /// duplicate card; other restored placeholders stay not open.
    private func configureSession() {
        guard !didConfigureSession else { return }
        didConfigureSession = true
        let manager = webViewManager
        sessionModel.onInstanceEvicted = { [weak manager] instanceID in
            manager?.evict(instanceID)
        }
        switch sessionModel.openFromAddressBar(Self.defaultPath) {
        case .opened(let instance):
            showOpenedInstance(instance)
        case .choose(let choices):
            presentInstanceChooser(choices)
        }
    }

    /// Address-bar submission: validate the input with the existing rules,
    /// then apply the instance open rule (new card, reuse a placeholder, or
    /// let the caller choose among running instances).
    private func openFromAddressBar(_ input: String) {
        do {
            let path = try normalizedPath(for: input)
            errorMessage = nil
            clearAddressBarFocusAndKeyboard()
            switch sessionModel.openFromAddressBar(path) {
            case .opened(let instance):
                presentInstance(instance)
            case .choose(let choices):
                presentInstanceChooser(choices)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Seam for ticket 06's running-instance chooser panel. It consumes the
    /// candidates and dispatches select (`activateInstance`), new
    /// (`createNewInstance(forPath:)`), or cancel (no-op). Until then, a
    /// submitted path with running instances leaves the session unchanged.
    private func presentInstanceChooser(_ choices: [Instance]) {
        onChooseRunningInstances?(choices)
    }

    /// Recent-visit tap rule: switch to a running instance, reuse a
    /// placeholder, or create a new running instance.
    private func openFromRecentVisit(_ input: String) {
        do {
            let path = try normalizedPath(for: input)
            showOpenedInstance(sessionModel.openFromRecentVisit(path))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Recent-visit long press: force a new same-path instance even when a
    /// running instance or placeholder already exists.
    private func forceNewInstance(forPath input: String) {
        do {
            let path = try normalizedPath(for: input)
            showOpenedInstance(sessionModel.createNewInstance(forPath: path))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Switch to a specific card: a running instance becomes visible, or a
    /// placeholder card is reloaded.
    private func activateInstance(_ id: Instance.ID) {
        guard let instance = sessionModel.activate(id) else { return }
        showOpenedInstance(instance)
    }

    /// Toggle between the two most recently used running instances. The
    /// entry button (ticket 06) disables itself when this is unavailable.
    private func switchToPreviousApp() {
        guard let instance = sessionModel.switchToPreviousApp() else { return }
        showOpenedInstance(instance)
    }

    /// Close a card: destroy its WebView, release its in-memory screenshot,
    /// and switch to the previous running instance, or enter the start page
    /// state when no running instance remains.
    private func closeInstance(_ id: Instance.ID) {
        sessionModel.close(id)
        webViewManager.close(id)
        guard let current = sessionModel.currentInstance else { return }
        showOpenedInstance(current)
    }

    /// Present the full-screen switcher. The switcher entries (ticket 06)
    /// call this; it drops the address-bar keyboard/focus and refreshes the
    /// visible instance's preview before showing the cards.
    func presentSwitcher() {
        clearAddressBarFocusAndKeyboard()
        webViewManager.refreshVisibleSnapshot()
        showingSwitcher = true
    }

    /// Switcher card tap: switch to a running instance or reload a placeholder,
    /// then close the switcher.
    private func selectFromSwitcher(_ id: Instance.ID) {
        showingSwitcher = false
        activateInstance(id)
    }

    /// Show an instance selected by a user action: reflect its last path in
    /// the address bar, drop the address-bar keyboard/focus, and display it.
    private func showOpenedInstance(_ instance: Instance) {
        pathInput = instance.lastPath
        errorMessage = nil
        clearAddressBarFocusAndKeyboard()
        presentInstance(instance)
    }

    /// Ensure the instance's WebView exists (created and loading its
    /// effective path on first show; reused as-is while running) and make it
    /// the visible instance.
    private func presentInstance(_ instance: Instance) {
        _ = webViewManager.createWebView(
            instanceID: instance.id,
            entryPath: instance.entryPath,
            lastPath: instance.lastPath
        )
        webViewManager.show(instance.id)
    }

    private func normalizedPath(for input: String) throws -> String {
        let url = try Self.core.resolvePath(input)
        return Self.core.relativePath(for: url)
    }

    /// Clear the keyboard state and the address-bar focus together.
    /// Otherwise hidesChrome turns true between the focus change and the
    /// keyboard-hide notification, and the chrome flashes away. The epoch
    /// also discards a keyboard-show notification that is still in flight.
    private func clearAddressBarFocusAndKeyboard() {
        keyboardVisible = false
        keyboardShowEpoch += 1
        addressBarFocused = false
    }

    /// Keep the address bar in step with the current instance's loads and
    /// remember every successfully loaded fixed-host path. An in-page load
    /// updates only the current instance's last path, title, address bar and
    /// recent visits; it never creates a card or switches instances.
    private func handleNavigation(_ event: ShellWebNavigationEvent) {
        guard let currentInstanceID = sessionModel.currentInstanceID,
              event.instanceID == currentInstanceID,
              case .didFinish(let navigatedURL, let title) = event.kind,
              Self.core.isOnFixedHost(navigatedURL) else { return }
        let path = Self.core.relativePath(for: navigatedURL)
        pathInput = path
        recentVisits.record(path)
        errorMessage = nil
        sessionModel.recordPageLoad(path: path, title: title)
    }
}

/// Bottom bar observing one instance's controller so back/forward disabled
/// states follow whichever instance is currently visible.
private struct ShellNavigationBar: View {
    @ObservedObject var controller: ShellWebController
    let onFind: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            navigationButton(
                systemImage: "chevron.backward",
                label: "返回",
                isEnabled: controller.canGoBack,
                action: controller.goBack
            )
            navigationButton(
                systemImage: "chevron.forward",
                label: "前进",
                isEnabled: controller.canGoForward,
                action: controller.goForward
            )
            navigationButton(
                systemImage: "arrow.clockwise",
                label: "刷新",
                action: controller.reload
            )
            navigationButton(
                systemImage: "magnifyingglass",
                label: "在页面内查找",
                action: onFind
            )
        }
        .padding(.horizontal, 16)
        .background(.bar, ignoresSafeAreaEdges: .bottom)
        .overlay(alignment: .top) { Divider() }
    }

    private func navigationButton(
        systemImage: String,
        label: String,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}
