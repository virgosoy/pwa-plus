// throwaway prototype：探一个设计问题 ——
// iOS 16.1.1 上，WKWebView + App-Bound Domains 能否同时启用
// Service Worker 离线 + WKScriptMessageHandler JS 桥，且一个注册域覆盖多个子路径。
// 不是生产代码。跑完按 TEST-PLAN.md 记结果即可丢弃。

import SwiftUI
import UIKit
import WebKit

// 改成你的 GitHub 用户名与仓库名（三处占位符都要换）
private let base = "https://virgosoy.github.io"
private let appA = base + "/pwa-plus/a/"
private let appB = base + "/pwa-plus/b/"

struct ContentView: View {
    @State private var url: URL = URL(string: appA)!
    @State private var reloadToken = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("子应用 a") { url = URL(string: appA)! }
                Button("子应用 b") { url = URL(string: appB)! }
                Button("重载") { reloadToken += 1 }
                Button("外域(应被拦)") { url = URL(string: "https://example.com/")! }
            }
            .font(.footnote)
            .buttonStyle(.bordered)
            .padding(8)

            Divider()

            WebView(url: $url, reloadToken: reloadToken)
        }
    }
}

struct WebView: UIViewRepresentable {
    @Binding var url: URL
    let reloadToken: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // 关键开关：配合 Info.plist 里的 WKAppBoundDomains
        config.limitsNavigationsToAppBoundDomains = true
        // JS 桥：网页调 window.webkit.messageHandlers.native.postMessage(...)
        config.userContentController.add(context.coordinator, name: "native")

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = context.coordinator
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {
        if context.coordinator.lastReloadToken != reloadToken {
            context.coordinator.lastReloadToken = reloadToken
            wv.reload()
            return
        }
        if wv.url?.absoluteString != url.absoluteString {
            wv.load(URLRequest(url: url))
        }
    }

    class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var lastReloadToken = 0

        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            let msg = "\(m.body)"
            DispatchQueue.main.async {
                let alert = UIAlertController(
                    title: "桥通了 ✅",
                    message: "native 收到：\(msg)",
                    preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                Self.topVC()?.present(alert, animated: true)
            }
        }

        func webView(_ wv: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) {
            // 访问非 app-bound 域会在这里失败（E4 观察点）
            NSLog("prototype 导航失败: \(e)")
        }

        static func topVC() -> UIViewController? {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
                .first(where: \.isKeyWindow)?
                .rootViewController
        }
    }
}

// XcodeGen 不会生成 Xcode 模板里的 App.swift，这里补上入口点。
@main
struct ABTestApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}
