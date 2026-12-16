# 04: 截图预览采集（内存）

**What to build:** 为切换器卡片采集并保存会话内预览截图，提供已回收 / 未打开状态的展示数据。

**Blocked by:** 02

**Status:** ready-for-agent

- [x] 离开运行中实例（切换或新建其他实例）时用 `WKWebView.takeSnapshot` 采集截图，按实例 id 存内存；已回收保留最后截图
- [x] 打开切换器时为当前实例补拍 / 刷新截图（异步更新，不阻塞界面）
- [x] 无截图或截图失败时回退文字占位（标题 / 相对路径），不影响切换与关闭
- [x] 展示数据包含卡片状态（运行中 / 已回收 / 未打开）与变灰标记
- [x] 关闭卡片时释放内存截图
- [x] 预览状态相关的纯逻辑在 `ShellCore` 单测
- [ ] 截图采集 App 层真机验收

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-16：已实现。`ShellCore` 新增 `SwitcherPreview`（实例 id、状态、是否有截图、变灰标记、标题优先回退入口相对路径的文字占位），新增 4 项单测。App 层新增 `InstancePreviewStore`（`@Published` 内存截图字典，按实例 id 存 `UIImage`；`takeSnapshot` 异步采集，只有最新一次采集生效，失败保留已有截图、无图则回退文字；`remove` 释放截图并作废在途采集）；`InstanceWebViewManager` 在 `show` 切走旧实例前采集截图、`close` 关闭卡片释放截图、`evict` 回收时保留截图（可见实例先补拍，WebView 等采集完成后销毁，并处理回收后在途采集期间恢复运行旧 WebView 的竞态）、`refreshVisibleSnapshot()` 作为工单 05 打开切换器时的补拍/刷新接缝；`ShellView` 的回收回调改走 `evict`、关闭卡片走 `close`。代码评审后修正：回收恢复竞态、隐藏实例误采集、在途采集丢弃刷新、失败清空旧截图、并发采集代次。`ios/ShellCore` 全量 109 项测试通过（新增 4 项）；`ios/App` 仅通过 `swift -frontend -parse` 语法检查（Windows 无 iOS SDK，无法编译/类型检查）；真机截图采集与内存释放验收待 macOS/Xcode 环境（并入工单 10）。
