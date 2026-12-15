# 02: 多 WebView 宿主与每实例控制器

**What to build:** App 层多 WKWebView 宿主管实例生命周期，每个运行中实例有独立 WebView、控制器、导航代理与桥 Coordinator；切换只切可见性、不重建页面。

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] 新增多 WebView 宿主（UIKit 容器 / `UIViewRepresentable`），按实例 id 管理：创建 WebView 并加载（最近加载相对路径回退入口路径）、切换可见性、销毁
- [ ] 隐藏的 WebView 保持全尺寸并留在容器层级中，仅切换可见性（如 `isHidden` / alpha / z 顺序）；不设零尺寸、不移出层级导致布局重算
- [ ] 每个实例独立 `ShellWebController`（返回 / 前进 / 刷新 / 查找作用于当前实例）
- [ ] 每实例独立导航策略与桥 Coordinator，配置沿用：`limitsNavigationsToAppBoundDomains`、`WKWebsiteDataStore.default()`、`native` 消息处理器、页面内查找、键盘交互收起
- [ ] `didFinish` 等导航回调能绑定到具体实例并上报上层
- [ ] 固定宿主校验、外域拦截、桥能力、页面内查找不回归
- [ ] 验证两个实例间切换不重新加载（真机或模拟器手动验证，页面输入内容保留）

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
