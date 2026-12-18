# 08: 切回焦点与滚动恢复

**What to build:** 切走时记录滚动位置与焦点元素，切回时恢复滚动；按设置决定是否自动恢复输入焦点与键盘。

**Blocked by:** 02, 07

**Status:** ready-for-agent

- [x] 切走当前实例前用 JS 记录滚动位置（`scrollX/scrollY`）与当前焦点元素标记
- [x] 切回运行中实例时恢复滚动位置
- [x] 设置开启（A）且离开前有焦点时，恢复该元素焦点并弹出键盘
- [x] 设置关闭（B）时不自动弹键盘；已输入文本与滚动仍保留
- [ ] 隐藏 / 显示 WebView 后页面状态（输入内容、逐页返回、滚动）不丢；真机验证 WebKit 默认行为，不稳定路径由 JS 兜底
- [x] 设置切换在下次切回生效
- [ ] 真机验收：输入到一半切走再切回可继续输入；对比输入往返流程顺滑

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-18：已实现。新增 `ios/App/InstancePageStateScript.swift`：切走前用 JS 在页面 `window` 上记录 `scrollX/scrollY` 与当前焦点元素标记（`data-pwa-plus-focus-marker`），并 blur 收起键盘；标记可跨“壳主动 blur 后再次记录”保留（`focusin` 监听区分用户重新聚焦）。切回时 JS 恢复滚动位置并消费状态；仅在设置「切回时恢复输入焦点」开启且找到先前焦点元素并实际取得焦点时，原生调用 `becomeFirstResponder()` 弹出键盘；关闭设置时只恢复滚动、不请求焦点。`InstanceWebViewManager.show(_:restoreInputFocus:)` 切换前等待 JS 记录完成再隐藏旧 WebView，恢复代次保护防止过期回调误弹/误收键盘；设置值在每次切回时读取，切换立即生效。`ShellView` 将切换器/选择面板的选择与关闭当前卡片后的自动切换延后到弹层 `onDismiss` 再执行，避免全屏遮罩/面板退场期间无法取得第一响应者；打开切换器时记录状态并收起键盘，关闭切换器返回当前实例时恢复滚动/焦点。代码评审后修正：无焦点标记/新实例不再调用 `becomeFirstResponder`；恢复后消费状态避免重复显示当前实例跳回旧滚动位置；切走前等待记录完成；关闭当前卡片不在遮罩下提前恢复焦点。本地验证：`ios/App` 改动仅通过 `swift -frontend -parse` 语法检查（Windows 无 iOS SDK，无法编译/类型检查）；`ios/ShellCore` 全量 128 项测试通过（本工单不涉及 `ShellCore` 改动，JS 滚动/焦点按 spec 属 App 层真机验收）。隐藏/显示后的 WebKit 默认行为、焦点/键盘恢复稳定性与输入往返真机验收待 macOS/Xcode 设备环境（并入工单 10）。
