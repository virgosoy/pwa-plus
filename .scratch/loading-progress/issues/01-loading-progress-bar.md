# 01: 网页加载进度条

**What to build:** 在网页区域顶边显示当前可见实例主框架加载进度的 2pt 细线：`ShellWebController` 用 KVO 发布 `isLoading` / `estimatedProgress`，`ShellView` 叠加 `LoadingProgressBar`，按约定的延迟、填满与淡出时序展示。

**Blocked by:** 无

**Status:** ready-for-human

- [x] `ShellWebController` 新增 `isLoading` 与 `estimatedProgress`（`@Published`），`attach` 时 KVO 观察 `WKWebView.isLoading` / `estimatedProgress`，`detach` 时释放并复位
- [x] 新增 `LoadingProgressBar`：网页区域顶边 2pt 主题色细线，宽度跟随 `estimatedProgress`，不拦截点击、无障碍隐藏
- [x] `ShellView.webArea` 叠加进度条：仅当前可见实例、且未显示启动页 / 切换器 / 选择面板 / 设置面板时显示；按 controller 身份隔离状态
- [x] 时序：开始加载后延迟约 200ms 再出现（期间完成则不出现）；完成（`estimatedProgress ≥ 0.99`）填到 100% 保持约 250ms 后淡出约 0.25s；失败（`< 0.99`）直接淡出；新加载中断正在进行的保持 / 淡出并重新开始
- [x] 更新 `docs/shell-restrictions.md` §1.2 与新增 `docs/setup/loading-progress-qa.md` 验收脚本
- [ ] 真机验收（按 `docs/setup/loading-progress-qa.md`，待 macOS/Xcode 或设备执行）

## Comments

- 2026-12-19：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/loading-progress/spec.md`。加载中「刷新」变「停止」按钮记入 `draft.md` §G，未排期。
- 2026-12-19：已实现。`ShellWebController` 将 `observe` 泛化为 `Equatable` 值并 KVO 观察 `isLoading` / `estimatedProgress`（`detach` 复位）；新增 `ios/App/LoadingProgressBar.swift`（200ms 延迟显示、完成填满保持 250ms 后淡出、失败直接淡出、epoch 使新加载中断旧动画）；`ShellView.webArea` 顶部叠加，仅在可见实例且未显示启动页/切换器/选择面板/设置面板时显示，`.id(ObjectIdentifier(controller))` 隔离实例状态；更新 `docs/shell-restrictions.md` §1.2/§5 与新增 `docs/setup/loading-progress-qa.md`。`ShellCore` 未改，无新增单测；`node scripts/check-doc-paths.mjs` 通过（21 个文件），`ios/App` 3 个改动文件通过 `swift -frontend -parse` 语法检查（Windows 无 iOS SDK，未编译/类型检查），真机验收待执行。
- 2026-12-19：按 `/mattpocock-skills:code-review` 修正。`ShellWebController` 用 `observeLoadState` 在主队列从 WebView 同步读取并一起发布 `isLoading` / `estimatedProgress`，消除完成判定竞态；`LoadingProgressBar` 完成保持 250ms 改为从填充动画结束后起算、失败淡出前无动画对齐当前进度、时间常量统一为秒并由 `nanoseconds(_:)` 换算、`growDuration` 更名 `transitionDuration`；`observe` 去掉多余 `Equatable` 约束；`ShellView` 抽出 `isShowingStartPage`；补 `docs/shell-restrictions.md` §5「实现」索引；规格/验收脚本「缓存」用词收紧；工单状态改为 `ready-for-human`（只剩真机验收）。
