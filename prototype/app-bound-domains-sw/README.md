# Prototype: App-Bound Domains + Service Worker + JS 桥共存

**throwaway**：只回答一个问题，跑完可丢弃。不是生产代码。

## 要回答的问题

在 iOS 16.1.1 真机上，一个 WKWebView 壳启用 App-Bound Domains（`WKAppBoundDomains` + `limitsNavigationsToAppBoundDomains = true`）时：

1. Service Worker 能否注册，并在离线时提供缓存？（E1）
2. JS 桥（`WKScriptMessageHandler`，网页 `window.webkit.messageHandlers.native.postMessage`）是否仍能到达原生？（E2）
3. 同一个注册域（`YOURNAME.github.io`）下的**多个子路径**是否都能拿到 SW + 桥，验证「一个域覆盖子路径」？（E3）
4. 访问清单外的域是否被拦（验证「不能任意 URL」）？（E4）

## 组成

- `native/AppShell.swift` — 单文件 SwiftUI 测试壳（WKWebView + 桥 + 导航按钮）
- `native/README.md` — 建 Xcode 工程 + Info.plist 键 + 签名步骤
- `web/index.html` + `web/sw.js` — 测试页，托管到 GitHub Pages
- `TEST-PLAN.md` — 4 个实验与记录表

## 前提

- 一台 iOS 16.1.1 的 iPhone。
- 一个开了 GitHub Pages 的仓库，托管 `web/` 内容。

## 无 Mac 怎么跑（推荐）

用 **GitHub Actions 构建 + TrollStore 安装**，全程不碰 Mac、不签名、无 7 天过期：

1. 把 `project.yml` 里的 `YOURNAME`、`AppShell.swift` 里的 `YOURNAME`/`YOURREPO` 换成真实值。
2. 推到 GitHub（触发 `.github/workflows/build-ios.yml`），下载产物 `ABTest-unsigned.ipa`。
3. 把产物传到 iPhone（AirDrop / 文件 App），在 **TrollStore** 里打开 → 永久安装。

> 有 Mac + Xcode 的话，也能走 `native/README.md` 里的本地直装路径（免费 Apple ID，7 天）。

## 结论怎么回流

按 `TEST-PLAN.md` 跑完，记下每项 PASS/FAIL，把结果带回来：

- E1+E2 都 PASS → ADR-0001「固定清单」方案成立，可进 `/grill-with-docs` 定壳的实现。
- 任一 FAIL → 离线退回原生 `WKURLSchemeHandler` 预取，桥的注入点需另测。
