# 02: 地址栏 + 路径校验

**What to build:** 增加地址栏；输入相对路径即可加载对应子应用；外域绝对 URL、空或非法输入给出可见提示；子应用内同域链接在壳内正常跳转、不打开 Safari；多个子应用共享同一存储（cookie/localStorage 共享）。

**Blocked by:** 01

**Status:** ready-for-agent

- [x] 输入相对路径（如 `/pwa-plus/a`）后加载该页面
- [x] 输入外域绝对 URL 时拒绝并给出提示
- [x] 空或非法输入有提示，不白屏
- [x] 同域链接在壳内跳转，不跳到 Safari
- [x] 子应用共享同一存储（登录态共享）

## Comments

- 2026-12-08：开始实现（与 01 的设备验收并行）。地址栏接入 `ShellCore.resolvePath`，失败时显示 `PathError` 的中文提示且保留当前页；示例页新增 `web/b/`，用同域链接和共享 `localStorage` 计数验证跳转与登录态共享。待真机手动测试后再勾选。
- 2026-12-08（续）：地址栏随同域导航同步并清除旧错误；`WKNavigationDelegate` 只放行固定宿主的 http(s) 导航；新增 `ShellCore.isOnFixedHost` 及单测。提交 afb7657、5be807d；本地 19 个用例全过。
- 2026-12-09：CI 通过（[run 48183633301](https://github.com/virgosoy/pwa-plus/actions/runs/48183633301)，含 02 代码）；`deploy-pages` 成功，`/pwa-plus/a/`、`/b/` 均 200。待真机验证地址栏、错误提示、同域跳转与共享计数。
- 2026-12-09：真机验收全部通过（iPhone 14 / iOS 16.1.1）：`/pwa-plus/b` 加载、地址栏随同域导航同步；外域 URL/空输入/`..`/非 HTTPS 均显示提示且当前页保留；a/b 同域互跳不跳 Safari；共享 localStorage 计数递增并在重启后保留。
