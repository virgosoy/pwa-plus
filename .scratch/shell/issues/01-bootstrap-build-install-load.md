# 01: 端到端骨架：构建 → 安装 → 加载固定宿主页面

**What to build:** 一个最小可用的壳：能由 CI 构建出未签名 IPA、用 iLoader 装到 iPhone，启动后加载固定宿主（`virgosoy.github.io`）上的一个默认子应用页面；固定宿主已声明为 App-Bound Domain，导航到外域会被拦。建立纯 Swift 的 `ShellCore` 模块并实现 `resolvePath`（含单测），WKWebView 只做薄封装。工程要带上原型已验证的构建要点：显式入口、Info.plist 放在 sources 之外、显式 scheme。

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] CI（GitHub Actions）构建出未签名 IPA；本机无 Mac，构建在 CI 完成
- [x] 用 iLoader 安装成功，启动后能加载固定宿主上的默认页面
- [x] 固定宿主声明为 App-Bound Domain；壳内导航到外域被拦
- [x] `ShellCore.resolvePath` 单测覆盖：合法多段路径、带查询参数、拒绝外域绝对 URL、空输入、路径穿越（`..`）
- [x] WKWebView 仅做薄封装，寻址逻辑在 `ShellCore`

## Comments

- 2026-12-08：骨架已实现。`ios/ShellCore`（Swift Package，XCTest）本地 16 个用例全通过；`ios/project.yml` 生成 `PwaPlus` 工程（显式 `@main`、`Info.plist` 在 sources 外、显式 scheme、`WKAppBoundDomains`）；`web/a/` 为默认子应用页；新增 `build-ios` 与 `deploy-pages` 工作流。
- 待人工验证：推送到 master 触发 CI → 下载 `PwaPlus-unsigned-ipa` → 用 iLoader 安装 → 打开默认页 `/pwa-plus/a/` → 点页内「外域链接」确认被拦。
- 2026-12-09：CI 已通过（[run 48183633301](https://github.com/virgosoy/pwa-plus/actions/runs/48183633301)，提交 35e21f0）：`test-shell-core` 与 `build-unsigned-ipa` 均成功，artifact `PwaPlus-unsigned-ipa`（约 40 KB）；`deploy-pages` 同步成功，`/pwa-plus/a/` 与 `/b/` 均返回 200。剩余仅真机安装与拦截验证。
- 2026-12-09：真机验收通过（iPhone 14 / iOS 16.1.1，其他电脑用 iLoader 安装的 run 48183633301 产物）。启动即加载 `/pwa-plus/a/` 默认页；页内外域链接被拦、不跳 Safari。
