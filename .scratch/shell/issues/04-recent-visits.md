# 04: 最近访问

**What to build:** 记录成功加载过的相对路径，本地持久化，自动去重，按最近使用排序；列表项可点击直接打开对应子应用；重启壳后列表仍在。

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] 成功加载后，该相对路径进入最近访问
- [ ] 自动去重，且最近使用的排在最前
- [ ] 重启壳后列表仍然存在
- [ ] 点击某一项直接加载对应子应用

## Comments

- 2026-12-09：最近访问已实现。`ShellCore.RecentVisits`（注入 `RecentVisitsStorage`）负责去重、最近优先排序与持久化；`ShellCore.relativePath(for:)` 把已加载 URL 转成地址栏/最近访问使用的相对路径（根路径归一到 `/`）。App 侧 `RecentVisitsModel` 用 `UserDefaults` 持久化，地址栏下方显示可横向滚动的最近访问胶囊，点击即经 `resolvePath` 重新加载。仅在固定宿主上的 `didFinish` 记录，失败、外域或被拦的导航不进入列表。新增 7 个单测（记录、去重前置、持久化、相对路径转换），本地 26 个用例全过；`swiftc -parse` 校验 App 源文件语法。待真机验证：重启后列表仍在、点击项直接打开对应子应用。
