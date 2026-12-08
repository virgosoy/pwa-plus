import Foundation
import ShellCore
import SwiftUI

struct ShellView: View {
    /// The default sub-app opened on launch. `web/a/` is published by the
    /// deploy-pages workflow at this path.
    private static let defaultPath = "/pwa-plus/a/"

    private let defaultURL: URL = {
        do {
            return try ShellCore().resolvePath(ShellView.defaultPath)
        } catch {
            preconditionFailure("Invalid default path \(ShellView.defaultPath): \(error)")
        }
    }()

    var body: some View {
        ShellWebView(url: defaultURL)
            .ignoresSafeArea(edges: .bottom)
    }
}
