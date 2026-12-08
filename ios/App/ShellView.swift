import Foundation
import ShellCore
import SwiftUI

struct ShellView: View {
    /// The default sub-app opened on launch. `web/a/` is published by the
    /// deploy-pages workflow at this path.
    private static let defaultPath = "/pwa-plus/a/"
    private static let defaultURL = try! ShellCore().resolvePath(defaultPath)

    private let core = ShellCore()

    @State private var address: String
    @State private var url: URL
    @State private var loadToken = 0
    @State private var errorMessage: String?

    init() {
        _address = State(initialValue: Self.defaultPath)
        _url = State(initialValue: Self.defaultURL)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("相对路径，如 /pwa-plus/a", text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(open)

                Button("打开", action: open)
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

            ShellWebView(url: url, loadToken: loadToken)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func open() {
        do {
            url = try core.resolvePath(address)
            loadToken += 1
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
