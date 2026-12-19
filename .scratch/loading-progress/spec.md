# pwa-plus 加载进度条 — Spec

Status: ready-for-agent

## Problem Statement

壳加载网页时没有任何加载反馈：首次打开子应用、重载占位卡片、刷新、页内同域链接跳转、返回 / 前进，都只是旧页面停在那里或短暂白屏，用户不知道是否正在加载、还要等多久。

多实例下每个运行中实例各自加载，用户只需要感知**当前可见实例**的加载状态。

## Solution

在**网页区域顶边**加一条确定进度细线，用 `WKWebView` 自带的 `estimatedProgress` 与 `isLoading` 驱动。每个实例的 `ShellWebController` 通过 KVO 发布这两个值；`ShellView` 只观察当前可见实例的控制器，把进度条叠加在网页区域最上层。

## User Stories

1. 作为设备主人，我打开子应用、重载占位卡片、点刷新、点页内同域链接或返回 / 前进时，能看到网页区域顶边一条细线按真实进度从左向右填充，知道页面正在加载、大概还要多久。
2. 作为设备主人，页面加载很快时（如命中 WebKit HTTP 缓存或 Service Worker 缓存）进度条不会闪一下。
3. 作为设备主人，加载完成后进度条填满再淡出；加载失败时直接淡出，不留在屏幕上，也不遮挡页面或拦截点击。
4. 作为设备主人，键盘弹出、顶底栏隐藏时，进度条仍显示在网页区域顶边（屏幕顶端）。
5. 作为设备主人，启动页、切换器、选择面板或设置面板显示时不显示进度条。
6. 作为设备主人，隐藏在后台的实例加载时不显示进度条；切回仍在加载的实例时能看到它的实时进度。

## Implementation Decisions

### 状态来源（App 层）

- `ios/App/ShellWebController.swift` 新增 `@Published private(set) var isLoading: Bool`（初始 `false`）与 `@Published private(set) var estimatedProgress: Double`（初始 `0`）。
- 在 `attach(_:)` 里用现有 `observe` / KVO 机制观察 `WKWebView.isLoading` 与 `WKWebView.estimatedProgress`（主队列投递，与 `canGoBack` / `canGoForward` 同一层）；`detach(_:)` 释放观察并复位为 `false` / `0`。
- 不修改 `ShellCore`（纯 UI 表现，无领域状态变化）；导航规则、桥、会话与设置持久化不变。

### 展示（SwiftUI）

- 新增 `ios/App/LoadingProgressBar.swift`：`@ObservedObject var controller: ShellWebController`，只负责把控制器的加载状态渲染成进度条。
- `ShellView.webArea` 的 ZStack 上叠加（`.overlay(alignment: .top)`）：仅当存在 `webViewManager.visibleController`，且没有显示启动页、切换器、选择面板或设置面板时显示；用 `.id(ObjectIdentifier(controller))` 按实例重置视图状态，实例间互不串扰。
- 形态：网页区域顶边，高 2pt，主题色（`Color.accentColor`），宽度 = 容器宽度 × `estimatedProgress`（夹在 0...1），位于网页内容上沿之上；`allowsHitTesting(false)`、`accessibilityHidden(true)`。
- 触发范围：可见实例的所有主框架加载（首次打开、占位重载、刷新、页内同域链接、返回 / 前进）。隐藏实例只更新自身控制器状态，不渲染进度条。
- 时序：
  - 观察到开始加载后延迟约 200ms 再出现（视图出现时已处于加载中——如切回正在加载的实例——同样先延迟）；延迟期间加载结束则不出现。
  - 显示期间宽度跟随 `estimatedProgress`；加载中发起新导航、进度重置时随之重新增长。
  - 加载完成（`isLoading` 变为 `false` 且 `estimatedProgress ≥ 0.99`）：填到 100%，填充动画结束后保持约 250ms 再淡出约 0.25s，然后复位。
  - 加载失败（`isLoading` 变为 `false` 且 `estimatedProgress < 0.99`）：宽度对齐当前 `estimatedProgress` 后直接淡出约 0.25s 并复位。
  - 新的加载开始会中断尚未结束的保持 / 淡出并重新开始延迟计时。
- 不做：刷新按钮变「停止」（见 `draft.md` §G，未排期）、加载失败提示 / 错误页、设置开关（始终显示）、切换器卡片上的进度。

## Out of Scope

- 加载中底栏「刷新」变「停止」按钮（已记录 `draft.md` §G，另行评估）。
- 加载失败提示条 / 错误页。
- 进度条显示设置开关。
- 切换器卡片、启动页等其他界面上的加载进度。

## Testing Decisions

- `ShellCore` 行为不变，不新增单测。
- `ios/App` 依赖 WebKit / SwiftUI，按仓库惯例不做单元测试，真机手动验收；验收步骤见 `docs/setup/loading-progress-qa.md`。

## Further Notes

- 相关文件：`ios/App/ShellWebController.swift`、`ios/App/ShellView.swift`、`ios/App/LoadingProgressBar.swift`、`docs/shell-restrictions.md`、`docs/setup/loading-progress-qa.md`。
- 目标设备：iPhone 14 / iOS 16.1.1，个人自用、自签名。
- 工单：`.scratch/loading-progress/issues/01-loading-progress-bar.md`。
