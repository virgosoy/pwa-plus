# 03: 返回 / 刷新

**What to build:** 提供「返回」与「刷新」两个操作，作用于当前子应用的 webview，让用户像浏览器一样使用。

**Blocked by:** 02

**Status:** ready-for-agent

- [x] 有浏览历史时，返回回到上一页；无历史时按钮状态合理（禁用或忽略）
- [x] 刷新重新加载当前页
- [x] 已注册 Service Worker 的页面刷新后仍可用

## Comments

- 2026-12-09：返回/刷新已实现。`ShellView` 底部新增浏览器式工具条：返回调用 `WKWebView.goBack()`，由 `ShellWebController` 用 KVO 同步 `canGoBack`，无返回项时按钮禁用；刷新调用 `WKWebView.reload()`。新增 `web/sw/` 自检子应用（Service Worker 缓存自身，页面显示 SW 状态、网络状态与渲染时间），用于验证刷新后 SW 页面仍可用。待真机验证后勾选。
- 2026-12-09：CI 通过（[run 48198389518](https://github.com/virgosoy/pwa-plus/actions/runs/48198389518)）：`test-shell-core` 与 `build-unsigned-ipa` 均成功；`deploy-pages` 成功，`/pwa-plus/sw/`、`/pwa-plus/sw/sw.js`、`/pwa-plus/a/` 均返回 200。剩余仅真机验证返回/刷新与 SW 页面刷新。
- 2026-12-09：真机验证通过（iPhone 14 / iOS 16.1.1，07 冒烟同一次运行）：重启后未跳转时返回按钮禁用；a→b 后返回可用并回到 a；刷新重载正常；`/pwa-plus/sw/` 飞行模式下点刷新仍完整显示且渲染时间更新。勾选全部 3 项。
