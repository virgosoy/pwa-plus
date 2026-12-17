# 06: 切换器入口、选择面板与启动页

**What to build:** 底栏与键盘上方入口、「上一个 app」按钮、地址栏同路径选择面板、最近访问长按交互、无运行实例时的最近访问启动页。

**Blocked by:** 03, 05

**Status:** ready-for-agent

- [x] 底栏新增「切换」与「上一个 app」按钮；现有返回 / 前进 / 刷新 / 查找保持可用；「上一个 app」不足两个运行中实例时禁用
- [x] 键盘弹出且 `hidesChrome` 为真时，键盘上方显示紧凑入口条：含「上一个 app」与「切换」
- [x] 地址栏提交命中运行中实例时弹出选择面板：列出该路径全部运行中实例（序号、缩略图、标题 / 当前相对路径），点选切换，另有「新建实例」；取消不改状态
- [x] 地址栏提交命中仅占位时不弹选择面板，直接复用占位
- [x] 最近访问 chips 点按 / 长按交互与无障碍标签补全
- [x] 无运行中实例时网页区域显示最近访问启动页：列出路径可点开；为空时提示用地址栏输入
- [x] 入口、选择面板、启动页只派发动作，不直接操作 WKWebView
- [ ] 手动 UI 验收：普通状态、键盘弹出状态、地址栏聚焦状态

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-17：已实现。`ShellCore` 新增 `InstanceChooserPresentation` / `InstanceChooserRow`（同入口路径运行中实例按最近使用倒序、`#序号` 徽标、标题优先回退当前相对路径、缩略图可用标记、当前实例标记、无障碍标签），新增 3 项单测；`ios/ShellCore` 全量 120 项测试通过。App 层新增 `InstanceChooserView.swift`（`InstanceChooserScreen` / `InstanceChooserPanel`：选择面板展示缩略图、徽标、标题/当前路径，点选切换、「新建实例」与「取消」均只派发回调）与 `StartPageView.swift`（无运行实例时覆盖网页区域，列出最近访问路径可点开，空列表提示用地址栏输入）；`ShellView` 底栏新增「上一个 app」（`canSwitchToPreviousApp` 控制禁用）与「切换」按钮，无运行实例时页面控制禁用但切换器入口仍可用；`hidesChrome` 为真时通过 `safeAreaInset` 在键盘上方显示紧凑入口条；地址栏命中运行实例改为 `.sheet(item:)` 弹出选择面板（取消/下滑不改状态），命中占位仍由核心直接复用不弹面板；最近访问 chips 补全「新建实例」无障碍自定义动作与提示文案，保留点按/长按手势；打开切换器时结束页面编辑以收起键盘；`presentSwitcher()` 公开供入口调用。入口、选择面板、启动页均只消费展示数据并派发动作，不直接操作 WKWebView。代码评审后修正：弹出选择面板时刷新当前可见实例截图；「上一个 app」切换前结束页面编辑以收起键盘；选择面板取消/下滑关闭时通过 `onDismiss` 把地址栏恢复为当前实例路径；`ShellCore` 抽出共享的最近使用排序与标题裁剪辅助并去掉 `canFind` 冗余参数。`ios/App` 仅通过 `swift-frontend -parse` 语法检查（Windows 无 iOS SDK，无法编译/类型检查）；手动 UI 验收（普通状态、键盘弹出状态、地址栏聚焦状态）需在 macOS/Xcode 或真机完成，并入工单 10。文档同步按工单 10 执行。
