import Foundation
import ShellCore
import SwiftUI

struct ShellView: View {
    /// The default sub-app opened on launch. `web/a/` is published by the
    /// deploy-pages workflow at this path.
    private static let defaultPath = "/pwa-plus/a/"
    private static let core = ShellCore()
    private static let defaultURL = try! core.resolvePath(defaultPath)

    @StateObject private var webController = ShellWebController()
    @StateObject private var recentVisits = RecentVisitsModel()
    @State private var pathInput: String
    @State private var url: URL
    @State private var loadToken = 0
    @State private var errorMessage: String?

    init() {
        _pathInput = State(initialValue: Self.defaultPath)
        _url = State(initialValue: Self.defaultURL)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("相对路径，如 /pwa-plus/a", text: $pathInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(submitPath)

                Button("打开", action: submitPath)
                    .buttonStyle(.borderedProminent)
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

            ShellWebView(
                url: url,
                loadToken: loadToken,
                controller: webController,
                onNavigate: handleNavigation
            )
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            navigationBar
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

    /// Browser-style back/reload controls under the web view.
    private var navigationBar: some View {
        HStack(spacing: 8) {
            navigationButton(
                systemImage: "chevron.backward",
                label: "返回",
                isEnabled: webController.canGoBack,
                action: webController.goBack
            )
            navigationButton(
                systemImage: "chevron.forward",
                label: "前进",
                isEnabled: webController.canGoForward,
                action: webController.goForward
            )
            navigationButton(
                systemImage: "arrow.clockwise",
                label: "刷新",
                action: webController.reload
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

    private func submitPath() {
        open(pathInput)
    }

    private func open(_ path: String) {
        do {
            url = try Self.core.resolvePath(path)
            pathInput = path
            loadToken += 1
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Keep the address bar in step with same-domain links tapped in the page
    /// and remember every successfully loaded fixed-host path.
    private func handleNavigation(_ navigatedURL: URL) {
        guard Self.core.isOnFixedHost(navigatedURL) else { return }
        let path = Self.core.relativePath(for: navigatedURL)
        pathInput = path
        recentVisits.record(path)
        errorMessage = nil
    }
}
