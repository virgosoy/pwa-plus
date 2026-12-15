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
    /// Used by the storage sheet when no instance is visible, so the sheet
    /// still renders with its reload button disabled.
    @StateObject private var detachedController = ShellWebController()
    @StateObject private var recentVisits = RecentVisitsModel()
    /// A single running instance until ticket 03 wires instance commands.
    @State private var launchInstanceID = UUID()
    @State private var pathInput: String
    @State private var errorMessage: String?
    @State private var showingStorageSheet = false
    @FocusState private var addressBarFocused: Bool
    @State private var keyboardVisible = false
    /// Bumped when a navigation dismisses the address bar, so a keyboard-show
    /// notification still in flight cannot hide the chrome.
    @State private var keyboardShowEpoch = 0

    init() {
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
        .onAppear(perform: ensureLaunchInstance)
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

    /// Recently loaded sub-app paths, newest first. Tapping one re-opens it.
    private var recentVisitsBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("最近访问")
                .font(.caption2)
                .foregroundColor(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(recentVisits.paths, id: \.self) { path in
                        Button {
                            open(path)
                        } label: {
                            Text(path)
                                .font(.footnote)
                                .lineLimit(1)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.secondary.opacity(0.15)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("打开 \(path)")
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
        open(pathInput)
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

    /// Create and show the default instance once on launch.
    private func ensureLaunchInstance() {
        guard webViewManager.createWebView(
            instanceID: launchInstanceID,
            entryPath: Self.defaultPath,
            lastPath: Self.defaultPath
        ) else { return }
        webViewManager.show(launchInstanceID)
    }

    private func open(_ path: String) {
        do {
            let url = try Self.core.resolvePath(path)
            pathInput = path
            errorMessage = nil
            // Clear the keyboard state and the address-bar focus together.
            // Otherwise hidesChrome turns true between the focus change and
            // the keyboard-hide notification, and the chrome flashes away.
            // The epoch also discards a keyboard-show notification that is
            // still in flight.
            keyboardVisible = false
            keyboardShowEpoch += 1
            addressBarFocused = false
            webViewManager.load(url: url, for: launchInstanceID)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Keep the address bar in step with same-domain links tapped in the page
    /// and remember every successfully loaded fixed-host path.
    private func handleNavigation(_ event: ShellWebNavigationEvent) {
        guard event.instanceID == launchInstanceID,
              case .didFinish(let navigatedURL, _) = event.kind,
              Self.core.isOnFixedHost(navigatedURL) else { return }
        let path = Self.core.relativePath(for: navigatedURL)
        pathInput = path
        recentVisits.record(path)
        errorMessage = nil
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
