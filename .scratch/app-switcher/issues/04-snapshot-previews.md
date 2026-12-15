# 04: 截图预览采集（内存）

**What to build:** 为切换器卡片采集并保存会话内预览截图，提供已回收 / 未打开状态的展示数据。

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] 离开运行中实例（切换或新建其他实例）时用 `WKWebView.takeSnapshot` 采集截图，按实例 id 存内存；已回收保留最后截图
- [ ] 打开切换器时为当前实例补拍 / 刷新截图（异步更新，不阻塞界面）
- [ ] 无截图或截图失败时回退文字占位（标题 / 相对路径），不影响切换与关闭
- [ ] 展示数据包含卡片状态（运行中 / 已回收 / 未打开）与变灰标记
- [ ] 关闭卡片时释放内存截图
- [ ] 预览状态相关的纯逻辑（如有）在 `ShellCore` 单测；截图采集 App 层真机验收

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
