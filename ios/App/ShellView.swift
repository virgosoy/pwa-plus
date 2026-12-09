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
        do {
            url = try Self.core.resolvePath(pathInput)
            loadToken += 1
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Keep the address bar in step with same-domain links tapped in the page.
    private func handleNavigation(_ navigatedURL: URL) {
        pathInput = Self.relativeText(for: navigatedURL)
        errorMessage = nil
    }

    private static func relativeText(for url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString
        }
        components.scheme = nil
        components.host = nil
        components.port = nil
        components.user = nil
        components.password = nil
        return components.string ?? url.path
    }
}
