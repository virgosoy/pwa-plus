# 11: 页面内搜索

**What to build:** 在壳内对当前子应用页面做文本查找（find-in-page）：底部导航栏加放大镜按钮，点按调起 iOS 16 系统查找条（`UIFindInteraction`），提供匹配计数、全部高亮、上一个/下一个、完成与硬件键盘 Cmd+F；不自建搜索 UI。

**Blocked by:** None

**Status:** ready-for-agent

- [ ] 底部导航栏为「返回 / 前进 / 刷新 / 查找」，四者等宽；查找按钮无障碍标签「在页面内查找」
- [ ] 点按查找调出系统查找条（随键盘出现），可输入并显示「第 n 个 / 共 m 个」、上一个/下一个、完成
- [ ] 查找期间按工单 10 规则隐藏壳的上下栏；键盘收起后恢复
- [ ] 页面主框架导航（点链接/返回/前进/刷新/地址栏打开新路径）后查找条自动退出（WebKit 行为）
- [ ] 同文档导航（`#`、`pushState`）保留查找会话（无公开回调，接受）
- [ ] 地址栏聚焦时点查找不冲突：先失焦，再让 webview 成为第一响应者
- [ ] `findInteraction` 不可用时安全返回，不崩溃
- [ ] 真机验收（iPhone 14 / iOS 16.1.1）：App-Bound Domains 下可正常查找；中文匹配正常；硬件键盘下的表现记录在案
- [ ] 不改 `ShellCore`、不加单测

## Device QA（iPhone 14 / iOS 16.1.1）

1. 构建安装后打开一个文本较多的子应用（如 `/pwa-plus/a/`）。
2. 底栏确认四个等宽按钮；点「查找」→ 系统查找条随键盘出现。
3. 输入中英文，确认「第 n 个 / 共 m 个」、上一个/下一个、完成可用。
4. 查找期间确认壳的上下栏隐藏；收起键盘后恢复。
5. 查找条打开时点链接 / 返回 / 前进 / 刷新 / 地址栏打开新路径 → 查找条自动退出。
6. 地址栏聚焦时点「查找」→ 焦点转移正常。
7. 重点：App-Bound Domains 下查找可正常工作。
8. 有硬件键盘则试 Cmd+F，记录查找条是否与底栏同屏。

## Comments

- 2026-12-11：由 `/grilling` 定案：
  - 范围 = 壳级 find-in-page，只搜当前页渲染文本；不碰子应用代码，不跨应用。
  - 入口 = 底部导航栏第四个放大镜按钮。
  - 路线 = iOS 16 系统 `UIFindInteraction`（`isFindInteractionEnabled = true` + `presentFindNavigator(showingReplace: false)`），不自建搜索条；匹配选项交给系统放大镜菜单，壳不加开关。
  - 生命周期 = 主框架导航由 WebKit 自动退出；同文档导航保留（`WKNavigationDelegate` 无公开回调）；壳拿不到查找面板开/关回调，靠键盘通知恢复栏位。
  - 已知限制 = 网页输入框聚焦时放大镜不可见（工单 10），需先收起键盘；硬件键盘下系统查找条可能与底栏同屏，真机验收兜底。
  - 范围外 = 替换、正则、选中文字预填、跨子应用搜索、搜索历史、键盘 accessory 入口。
- 2026-12-11：已实现并本地检查：`ShellWebView` 开启 `isFindInteractionEnabled`；`ShellWebController.presentFind()` 先 `becomeFirstResponder()` 再 `presentFindNavigator(showingReplace: false)`，`findInteraction` 为 nil 时安全返回；`ShellView` 底栏在刷新后加「查找」并先清地址栏焦点。`swift test` 48 项通过；`swift -frontend -parse` App 层无报错。待真机验收后勾选。
- 2026-12-11：CI `build-ios` 通过（[run 48679797584](https://github.com/virgosoy/pwa-plus/actions/runs/48679797584)）：`xcodebuild` 编译通过，确认 `isFindInteractionEnabled` / `presentFindNavigator` 在 iOS 16.1 SDK 下可用。剩余仅真机验收。
