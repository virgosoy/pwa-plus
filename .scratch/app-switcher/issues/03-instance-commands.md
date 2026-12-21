# 03: 打开 / 切换 / 关闭命令接线

**What to build:** 把 `ShellView` 的单 URL / `loadToken` 重新导航模型替换为实例命令，按 spec 打开与关闭规则接线。

**Blocked by:** 01, 02

**Status:** ready-for-agent

- [x] 移除单 URL 重新导航模型；地址栏提交走实例打开规则（无卡片新建；仅占位则复用；命中运行实例时的选择面板接缝由 06 补全，先留回调）
- [x] 最近访问点按（运行实例切换 / 占位复用 / 新建）与长按（强制新建）接线
- [x] 页内 `didFinish` 只更新当前实例的最近加载相对路径、标题、地址栏输入框和最近访问记录；不产生新卡片
- [x] 关闭卡片命令：销毁 WebView / 移除占位；关闭当前切到上一个最近使用运行实例；无运行实例进入启动页状态
- [x] 「上一个 app」命令：在最近使用的两个运行中实例间往返；不足两个时禁用
- [x] 启动恢复最近使用的卡片为运行中实例（~~沿用默认打开 `/pwa-plus/a/`~~，2026-12-21 修订）：按占位复用规则加载其 `lastPath`（无效回退 `entryPath`），其他恢复卡片保持「未打开」；无恢复卡片时停在启动页，地址栏初始为空
- [x] 接入会话持久化存储适配（UserDefaults）；最近访问格式与行为不变
- [x] 现有地址栏校验、错误提示、键盘隐藏 chrome（`hidesChrome`）规则保持

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-15：已实现。`ShellView` 移除单 URL / `loadToken` 重新导航模型与 `InstanceWebViewManager.load(url:for:)`，新增 `InstanceSessionModel` 桥接 `InstanceSession` 与 SwiftUI 并接入 `UserDefaultsSessionStorage`（及设置存储适配）。地址栏提交保留原有 `resolvePath` 校验与错误提示，按 `openFromAddressBar` 规则新建/复用占位/命中运行实例时调用 `onChooseRunningInstances` 回调接缝（面板由 06 补全）；最近访问点按走 `openFromRecentVisit`、长按走 `createNewInstance`；`didFinish` 仅处理当前实例并调用 `recordPageLoad` 更新 `lastPath`/标题、地址栏与最近访问；实现 `closeInstance`、`activateInstance`、`switchToPreviousApp` 命令并在 LRU 回收回调销毁 WebView；启动按默认路径打开并复用同入口恢复占位；`hidesChrome` 与键盘/地址栏焦点清理规则沿用。`ShellCore.InstanceSession` 新增 `runningInstances`、`previousAppTarget` 与 `switchToPreviousApp()`，新增 2 项 previous app 测试。`swift test` 105 项全过；`ios/App` 仅通过 `swift -frontend -parse` 语法检查（Windows 无 iOS SDK，无法编译/类型检查），真机/模拟器手动验收待 macOS/Xcode 环境。
- 2026-12-21：修订启动规则。原「默认打开 `/pwa-plus/a/`」改为启动恢复最近使用的卡片：`ShellCore.InstanceSession` 新增 `restoreOnLaunch()`（复用 `activate` 的占位激活与 `lastPath` 回退规则，空会话返回 `nil`）；`InstanceSessionModel` 透传；`ShellView.configureSession()` 改为调用它，有实例则显示、无实例停在启动页，移除 `defaultPath` 硬编码并把地址栏初始值改为空；存盘截图只加载给恢复后仍为 `notOpen` 的卡片。`ShellCore` 新增 3 项启动恢复单测。规格、ADR-0005 与相关 QA 文档已同步。
