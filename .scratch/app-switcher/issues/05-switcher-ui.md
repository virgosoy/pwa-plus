# 05: 切换器界面外壳（可替换）

**What to build:** 整屏卡片切换器 SwiftUI 界面，消费展示数据、派发切换 / 关闭动作；核心逻辑不写在 View 中。

**Blocked by:** 03, 04

**Status:** ready-for-agent

- [x] 定义切换器展示数据与动作接缝（卡片数组、状态、徽标、预览引用；选择 / 关闭回调），SwiftUI 视图只读数据并回调
- [x] 整屏卡片视图按最近使用倒序，包含当前实例卡片
- [x] 卡片显示：截图或文字占位、名称（页面声明优先，缺失用入口相对路径）、同路径多实例的 `#序号` 徽标
- [x] 已回收卡片：截图变灰 +「已回收，点按重新加载」；未打开卡片：有截图则变灰 +「未打开，点按重新加载」，否则文字占位
- [x] 点按卡片切换 / 重载占位；上滑或 × 关闭卡片；带无障碍标签
- [x] 空状态不出现假卡片
- [x] 切换器外壳与核心解耦：更换 UI 形态不需要改 `ShellCore` 或实例管理
- [ ] 手动 UI 验收：截图、徽标、状态文案、关闭、排序

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-17：已实现。`ShellCore` 新增 `SwitcherPresentation` / `SwitcherCard`（按最近使用倒序、名称标题优先回退入口相对路径、同入口多卡片 `#序号` 徽标、运行中/已回收/未打开状态文案、预览引用与变灰、无障碍标签、空状态无卡片），新增 8 项单测。App 层新增 `SwitcherView`（整屏横向卡片视图：截图或文字占位、变灰、徽标、当前卡片高亮、点按选择、上滑与 × 关闭、无障碍标签、空状态）与 `SwitcherScreen`（把 `InstanceSessionModel.cards` 和 `InstancePreviewStore` 组合为展示数据并接入回调）；`ShellView` 通过 `fullScreenCover` 呈现 `SwitcherScreen`，新增 `presentSwitcher()` 接缝供工单 06 的入口调用（打开时清理地址栏焦点并调用 `refreshVisibleSnapshot()`），选择走 `activateInstance`，关闭走 `closeInstance`。代码评审后修正：展示层自行保证 MRU 排序、关闭按钮无障碍标签带徽标、无障碍提示按实例状态判断、卡片改为横向整屏滚动以避免与上滑关闭手势冲突、去掉多余委托。`ios/ShellCore` 全量 117 项测试通过；`ios/App` 仅通过 `swift -frontend -parse` 语法检查（Windows 无 iOS SDK，无法编译/类型检查）；手动 UI 验收与真机截图/手势验证并入工单 10（入口由工单 06 提供）。
- 2026-12-18：工单 10 文档同步时核对偏差：app-switcher spec 的 User Story 18 与 Implementation Decisions 写「manifest 名称/图标优先，否则 `document.title`，再否则入口相对路径 + 默认图标」；当前实现只取加载完成时的页面标题作为卡片名称（无标题回退入口相对路径），未解析 manifest、卡片无页面图标。`docs/shell-restrictions.md` §1.6 与 `docs/sub-app-development.md` §2 已按当前实现如实描述；如需 manifest/图标，另开新工单。
