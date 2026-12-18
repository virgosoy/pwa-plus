# 07: 设置面板改版

**What to build:** 顶栏齿轮面板更名为「设置」并按分组重排，加入三个切换器设置项并持久化。

**Blocked by:** 01

**Status:** ready-for-agent

- [x] 顶栏齿轮入口与面板标题改为「设置」（无障碍标签同步）；分「切换器」「存储与清理」两组
- [x] 「切回时恢复输入焦点」开关，默认开（开 = 自动恢复焦点和键盘，关 = 不自动弹键盘）
- [x] 「保留实例个数」默认 4、范围 1~6；调低时立即触发已有运行实例的 LRU 回收（不含当前）
- [x] 「重启后保留切换器截图」开关，默认关；说明占用磁盘空间；关闭时删除已保存截图文件
- [x] 「存储与清理」组保留现有网站数据表格、两档清理、清空最近访问；新增「切换器截图」清理入口（显示已保存数量并可清除）
- [x] 设置值持久化，重启后保留
- [x] 现有存储清理行为与 ShellCore 测试不回归
- [ ] 手动 UI 验收

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-18：已实现。`ShellView` 顶栏齿轮无障碍标签与面板标题改为「设置」，面板改为「切换器」「存储与清理」两组（原 `StorageSheet` 改为 `SettingsSheet.swift`）。「切换器」组含「切回时恢复输入焦点」开关、「保留实例个数」步进器（1~6）和「重启后保留切换器截图」开关（说明占用磁盘空间）；`AppSettingsModel` 作为 SwiftUI 可观察包装，写回 `AppSettings` 并经 `UserDefaultsAppSettingsStorage` 持久化，调低保留个数经既有观察者在 `InstanceSession` 立即回收超出的非当前实例。「存储与清理」组保留网站数据表格、口径说明、清空最近访问与两档清理，新增「切换器截图」已保存数量与确认清除入口。`ShellCore` 新增 `SwitcherScreenshotStore`（统计/清除沙盒截图文件）与 `SwitcherScreenshotRetention`（设置关闭时及关闭状态启动时删除已保存截图），`AppSettings` 新增 `keepSwitcherScreenshots` 观察者并抽取观察者注册表；App 层提供沙盒目录默认位置。截图实际写入与重启显示仍属工单 09。`ios/ShellCore` 128 项测试全过（新增 8 项：截图存储 6、设置观察者 1、调低回收回调 1）；App 文件 `swift -frontend -parse` 通过（Windows 无 iOS SDK，无法编译/类型检查）；手动 UI 与真机验收待 macOS/Xcode 环境（并入工单 10）。
