# 02: 多 WebView 宿主与每实例控制器

**What to build:** App 层多 WKWebView 宿主管实例生命周期，每个运行中实例有独立 WebView、控制器、导航代理与桥 Coordinator；切换只切可见性、不重建页面。

**Blocked by:** 01

**Status:** ready-for-agent

- [x] 新增多 WebView 宿主（UIKit 容器 / `UIViewRepresentable`），按实例 id 管理：创建 WebView 并加载（最近加载相对路径回退入口路径）、切换可见性、销毁
- [x] 隐藏的 WebView 保持全尺寸并留在容器层级中，仅切换可见性（如 `isHidden` / alpha / z 顺序）；不设零尺寸、不移出层级导致布局重算
- [x] 每个实例独立 `ShellWebController`（返回 / 前进 / 刷新 / 查找作用于当前实例）
- [x] 每实例独立导航策略与桥 Coordinator，配置沿用：`limitsNavigationsToAppBoundDomains`、`WKWebsiteDataStore.default()`、`native` 消息处理器、页面内查找、键盘交互收起
- [x] `didFinish` 等导航回调能绑定到具体实例并上报上层
- [x] 固定宿主校验、外域拦截、桥能力、页面内查找不回归
- [ ] 验证两个实例间切换不重新加载（真机或模拟器手动验证，页面输入内容保留）

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-15：已实现。App 层新增 `InstanceWebViewManager`（按实例 id 管理 WebView、独立 `ShellWebController` 与每个实例的 `InstanceWebViewCoordinator`；创建时解析最近加载相对路径，无效/非固定宿主回退入口路径；`isHidden` + z 顺序切换可见性，隐藏 WebView 由 `ShellWebContainerView` 保持全尺寸并留在层级中；销毁时注销 `native` 处理器并 detach 控制器）与 `ShellWebHost`（`UIViewRepresentable`）。`ShellView` 改用多 WebView 宿主，单实例 `launchInstanceID` 暂保留至工单 03 接线实例命令；导航栏观察当前实例控制器，存储面板回退到未挂载控制器以保持渲染。导航回调带实例 id 与事件类型（didStart/didFinish/didFail；didStart/didFail 使用待导航请求 URL，避免取到旧页面 URL）。代码评审后修正了 didStart/didFail URL 取错、无可见实例时存储面板空白、容器双重尺寸机制与未使用 API。本地验证：`ios/App` 改动仅能 `swift -frontend -parse` 语法通过（Windows 无 iOS SDK，无法编译/类型检查）；`ios/ShellCore` 全量 103 项测试通过。手动真机/模拟器验证（含两实例切换不重载）待 macOS/Xcode 环境；且需工单 03 接线后才能从 UI 创建第二个实例。
