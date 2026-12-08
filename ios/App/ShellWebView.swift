import Foundation
import SwiftUI
import WebKit

/// Thin WKWebView wrapper. Path resolution/validation lives in `ShellCore`;
/// this view only applies the configuration the shell needs.
struct ShellWebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // App-Bound Domains: enables Service Worker support on the fixed host
        // and blocks navigation to any other domain (ADR-0001).
        configuration.limitsNavigationsToAppBoundDomains = true
        // Sub-apps share cookies/localStorage (no isolation).
        configuration.websiteDataStore = .default()

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.load(URLRequest(url: url))
        context.coordinator.loadedURL = url
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.loadedURL != url else { return }
        context.coordinator.loadedURL = url
        webView.load(URLRequest(url: url))
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var loadedURL: URL?
    }
}
