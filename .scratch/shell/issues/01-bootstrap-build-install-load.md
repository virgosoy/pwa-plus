# 01: 端到端骨架：构建 → 安装 → 加载固定宿主页面

**What to build:** 一个最小可用的壳：能由 CI 构建出未签名 IPA、用 iLoader 装到 iPhone，启动后加载固定宿主（`virgosoy.github.io`）上的一个默认子应用页面；固定宿主已声明为 App-Bound Domain，导航到外域会被拦。建立纯 Swift 的 `ShellCore` 模块并实现 `resolvePath`（含单测），WKWebView 只做薄封装。工程要带上原型已验证的构建要点：显式入口、Info.plist 放在 sources 之外、显式 scheme。

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] CI（GitHub Actions）构建出未签名 IPA；本机无 Mac，构建在 CI 完成
- [ ] 用 iLoader 安装成功，启动后能加载固定宿主上的默认页面
- [ ] 固定宿主声明为 App-Bound Domain；壳内导航到外域被拦
- [ ] `ShellCore.resolvePath` 单测覆盖：合法多段路径、带查询参数、拒绝外域绝对 URL、空输入、路径穿越（`..`）
- [ ] WKWebView 仅做薄封装，寻址逻辑在 `ShellCore`
