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
    @State private var pathInput: String = ShellView.defaultPath
    @State private var errorMessage: String?
    @State private var showingSettings = false
    @State private var showingSwitcher = false
    @State private var pendingChooser: PendingInstanceChooser?
    /// An instance chosen (or auto-selected by closing the current card) while
    /// a switcher cover or chooser sheet is up; applied after dismissal so the
    /// restored page can take first responder and raise the keyboard.
    @State private var pendingActivation: Instance.ID?
    @FocusState private var addressBarFocused: Bool
    @State private var keyboardVisible = false
    /// Bumped when a navigation dismisses the address bar, so a keyboard-show
    /// notification still in flight cannot hide the chrome.
    @State private var keyboardShowEpoch = 0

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

                    Button(action: presentSettings) {
                        Image(systemName: "gearshape")
                            .font(.title3)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("设置")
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

            webArea
        }
        .onAppear(perform: configureSession)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if hidesChrome {
                compactEntryBar
            } else {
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
        .sheet(isPresented: $showingSettings) {
            SettingsSheet(
                recentVisits: recentVisits,
                webController: webViewManager.visibleController ?? detachedController,
                appSettings: sessionModel.settingsModel
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showingSwitcher, onDismiss: switcherDismissed) {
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

    /// The multi-WebView host, with the recent-visits start page covering it
    /// when no instance is running. The host stays mounted so hiding the start
    /// page never removes WebViews from the container hierarchy.
    private var webArea: some View {
        ZStack {
            ShellWebHost(
                manager: webViewManager,
                onNavigationEvent: handleNavigation
            )
            if isShowingStartPage {
                StartPageView(
                    paths: recentVisits.paths,
                    onOpen: openFromRecentVisit
                )
            }
        }
        .overlay(alignment: .top) {
            if showsLoadingProgressBar, let controller = webViewManager.visibleController {
                LoadingProgressBar(controller: controller)
                    .id(ObjectIdentifier(controller))
            }
        }
        .sheet(item: $pendingChooser, onDismiss: chooserDismissed) { chooser in
            InstanceChooserScreen(
                previews: webViewManager.previews,
                choices: chooser.choices,
                currentInstanceID: sessionModel.currentInstanceID,
                onSelect: selectFromChooser,
                onCreateNew: createNewFromChooser,
                onCancel: cancelChooser
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    /// True once the session is configured and no instance is visible.
    private var isShowingStartPage: Bool {
        didConfigureSession && sessionModel.isShowingStartPage
    }

    /// The loading progress bar belongs to the visible running instance only,
    /// and is hidden while the start page or a shell panel covers the page.
    private var showsLoadingProgressBar: Bool {
        guard webViewManager.visibleController != nil else { return false }
        if showingSwitcher || showingSettings || pendingChooser != nil { return false }
        return !isShowingStartPage
    }

    /// After the chooser closes, keep the address bar in step with the current
    /// instance: cancel restores its path, while select / create-new already
    /// moved the current instance and set the same value. A selected running
    /// instance is activated only now, once the sheet no longer owns the
    /// window, so its restored input focus can raise the keyboard.
    private func chooserDismissed() {
        restoreAddressBarAfterChooser()
        guard let id = pendingActivation else { return }
        pendingActivation = nil
        activateInstance(id)
    }

    private func restoreAddressBarAfterChooser() {
        if let current = sessionModel.currentInstance {
            pathInput = current.lastPath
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
                            .accessibilityHint("点按打开，长按新建实例")
                            .accessibilityAction(.default) {
                                openFromRecentVisit(path)
                            }
                            .accessibilityAction(named: Text("新建实例")) {
                                forceNewInstance(forPath: path)
                            }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    /// Bottom bar: browser controls plus the switcher entries. When no
    /// instance is running (start page), the page controls are disabled but
    /// the switcher entries stay usable for placeholder cards.
    @ViewBuilder
    private var navigationBar: some View {
        if let controller = webViewManager.visibleController {
            ShellNavigationBar(
                controller: controller,
                canSwitchToPreviousApp: sessionModel.canSwitchToPreviousApp,
                onPreviousApp: switchToPreviousApp,
                onShowSwitcher: presentSwitcher,
                onFind: presentFind
            )
        } else {
            ShellNavigationBarPlaceholder(
                canSwitchToPreviousApp: sessionModel.canSwitchToPreviousApp,
                onPreviousApp: switchToPreviousApp,
                onShowSwitcher: presentSwitcher
            )
        }
    }

    /// Compact entry bar shown above the keyboard while the chrome is hidden.
    private var compactEntryBar: some View {
        HStack(spacing: 12) {
            compactEntryButton(
                systemImage: "arrow.left.arrow.right",
                label: "上一个 app",
                isEnabled: sessionModel.canSwitchToPreviousApp,
                action: switchToPreviousApp
            )
            compactEntryButton(
                systemImage: "rectangle.stack",
                label: "切换",
                action: presentSwitcher
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(.bar, ignoresSafeAreaEdges: .bottom)
        .overlay(alignment: .top) { Divider() }
    }

    private func compactEntryButton(
        systemImage: String,
        label: String,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(label, systemImage: systemImage)
                .font(.footnote.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.secondary.opacity(0.15)))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .disabled(!isEnabled)
        .accessibilityLabel(label)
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

    /// Opens the settings sheet. Drop address-bar focus so the keyboard does
    /// not stay up behind it.
    private func presentSettings() {
        addressBarFocused = false
        showingSettings = true
    }

    /// Create and show the default instance once on launch. A restored
    /// placeholder with the same entry path is reused instead of adding a
    /// duplicate card; other restored placeholders stay not open.
    private func configureSession() {
        guard !didConfigureSession else { return }
        didConfigureSession = true
        let manager = webViewManager
        let settings = sessionModel.settings
        manager.configureScreenshotPersistence {
            settings.keepSwitcherScreenshots
        }
        sessionModel.settingsModel.onSavedScreenshotsCleared = { [weak manager] in
            manager?.purgeSavedPreviews()
        }
        manager.loadSavedPreviews(
            for: sessionModel.cards.filter { $0.state == .notOpen }.map(\.id)
        )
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

    /// Present the running-instance chooser for an address-bar submission that
    /// matches running instances. Opening the panel changes no session state;
    /// cancelling or dismissing it likewise leaves the session unchanged.
    private func presentInstanceChooser(_ choices: [Instance]) {
        webViewManager.refreshVisibleSnapshot()
        pendingChooser = PendingInstanceChooser(choices: choices)
    }

    private func selectFromChooser(_ id: Instance.ID) {
        pendingActivation = id
        pendingChooser = nil
    }

    private func createNewFromChooser(_ path: String) {
        pendingChooser = nil
        showOpenedInstance(sessionModel.createNewInstance(forPath: path))
    }

    private func cancelChooser() {
        pendingChooser = nil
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
    /// and, when the closed card was current, switch to the previous running
    /// instance or enter the start page state when none remains.
    private func closeInstance(_ id: Instance.ID) {
        let wasCurrent = sessionModel.currentInstanceID == id
        sessionModel.close(id)
        webViewManager.close(id)
        guard wasCurrent else { return }
        if showingSwitcher {
            // Present the auto-selected instance after the cover dismisses so
            // its restored input focus can raise the keyboard.
            pendingActivation = sessionModel.currentInstanceID
        } else if let current = sessionModel.currentInstance {
            showOpenedInstance(current)
        }
    }

    /// Present the full-screen switcher. It drops the address-bar focus, ends
    /// page editing so the keyboard cannot cover the switcher, and refreshes
    /// the visible instance's preview before showing the cards.
    func presentSwitcher() {
        clearAddressBarFocusAndKeyboard()
        webViewManager.recordPageStateAndDismissKeyboard()
        webViewManager.refreshVisibleSnapshot()
        showingSwitcher = true
    }

    /// Switcher card tap: remember the choice and dismiss the switcher. The
    /// instance is activated once the cover finishes dismissing so its restored
    /// input focus can raise the keyboard.
    private func selectFromSwitcher(_ id: Instance.ID) {
        pendingActivation = id
        showingSwitcher = false
    }

    private func switcherDismissed() {
        if let id = pendingActivation {
            pendingActivation = nil
            activateInstance(id)
        } else if let current = sessionModel.currentInstance {
            // Dismissing the switcher returns to the current page; restore its
            // scroll/focus state now that the cover no longer owns the window.
            showOpenedInstance(current)
        }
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
        webViewManager.show(
            instance.id,
            restoreInputFocus: sessionModel.settings.restoreInputFocus
        )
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

/// Address-bar running-instance chooser request. Carries the matching running
/// instances; the sheet reads them and dispatches select / create-new /
/// cancel actions.
private struct PendingInstanceChooser: Identifiable {
    let id = UUID()
    let choices: [Instance]
}

/// Bottom bar observing one instance's controller so back/forward disabled
/// states follow whichever instance is currently visible.
private struct ShellNavigationBar: View {
    @ObservedObject var controller: ShellWebController
    let canSwitchToPreviousApp: Bool
    let onPreviousApp: () -> Void
    let onShowSwitcher: () -> Void
    let onFind: () -> Void

    var body: some View {
        ShellNavigationBarContent(
            canGoBack: controller.canGoBack,
            canGoForward: controller.canGoForward,
            canReload: controller.canReload,
            canSwitchToPreviousApp: canSwitchToPreviousApp,
            onBack: controller.goBack,
            onForward: controller.goForward,
            onReload: controller.reload,
            onPreviousApp: onPreviousApp,
            onShowSwitcher: onShowSwitcher,
            onFind: onFind
        )
    }
}

/// Bottom bar shown while no instance is running: page controls are disabled,
/// while the switcher entries remain available for placeholder cards.
private struct ShellNavigationBarPlaceholder: View {
    let canSwitchToPreviousApp: Bool
    let onPreviousApp: () -> Void
    let onShowSwitcher: () -> Void

    var body: some View {
        ShellNavigationBarContent(
            canGoBack: false,
            canGoForward: false,
            canReload: false,
            canSwitchToPreviousApp: canSwitchToPreviousApp,
            onBack: {},
            onForward: {},
            onReload: {},
            onPreviousApp: onPreviousApp,
            onShowSwitcher: onShowSwitcher,
            onFind: {}
        )
    }
}

private struct ShellNavigationBarContent: View {
    let canGoBack: Bool
    let canGoForward: Bool
    let canReload: Bool
    let canSwitchToPreviousApp: Bool
    let onBack: () -> Void
    let onForward: () -> Void
    let onReload: () -> Void
    let onPreviousApp: () -> Void
    let onShowSwitcher: () -> Void
    let onFind: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            navigationButton(
                systemImage: "chevron.backward",
                label: "返回",
                isEnabled: canGoBack,
                action: onBack
            )
            navigationButton(
                systemImage: "chevron.forward",
                label: "前进",
                isEnabled: canGoForward,
                action: onForward
            )
            navigationButton(
                systemImage: "arrow.clockwise",
                label: "刷新",
                isEnabled: canReload,
                action: onReload
            )
            navigationButton(
                systemImage: "magnifyingglass",
                label: "在页面内查找",
                isEnabled: canReload,
                action: onFind
            )
            navigationButton(
                systemImage: "arrow.left.arrow.right",
                label: "上一个 app",
                isEnabled: canSwitchToPreviousApp,
                action: onPreviousApp
            )
            navigationButton(
                systemImage: "rectangle.stack",
                label: "切换",
                action: onShowSwitcher
            )
        }
        .padding(.horizontal, 12)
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
