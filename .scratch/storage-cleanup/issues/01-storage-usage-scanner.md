# 01: 存储统计核心（ShellCore）

**What to build:** 在 `ShellCore` 增加纯 Swift 的网站数据统计：扫描给定目录、按文件大小求和、映射四个分类；增加来源 / 报告模型和并发测量的报告服务，供 App 层注入目录扫描与 WebKit SPI 提供者。所有逻辑可单测，不依赖 WebKit / UIKit。

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] 新增 `StorageSource`（`.webKit` / `.directoryScan`）、`StorageCategory`（`.httpCache` / `.offlineData` / `.localData` / `.other`）、`StorageUsage`（source、totalBytes、bytesByCategory）、`StorageReport`（各来源结果 + 已启用来源集合）
- [ ] `StorageUsageScanner`：接收根目录与「目录 → 分类」映射；递归扫描普通文件、跳过符号链接；按文件大小求和；未知文件归入「其他」；目录缺失为 0；根目录不可读返回失败
- [ ] `StorageUsageProviding` 协议（`async throws -> StorageUsage`）；`StorageReportService` 并发测量已启用来源，**不使用回退替换**
- [ ] 报告保留失败状态：一个来源失败不影响另一个；两边失败时报告为空；只注入目录扫描提供者时报告里没有 WebKit 来源
- [ ] `RecentVisits.removeAll()`：清空列表并持久化
- [ ] 单测：总量 / 四个分类 / 未知文件 / 目录缺失 / 根目录不可读；报告服务两边成功、一边失败、两边失败、只启用扫描；`removeAll`
- [ ] 不引入 WebKit / UIKit 依赖；`swift test` 全过

## Comments

- 2026-12-11：由 `/grill-with-docs` 定案。所有子应用共享同一 origin，统计只做整体值；不按子应用拆分。目录布局与分类见 `.scratch/storage-cleanup/spec.md`。报告服务必须保留每个来源的失败状态，不能用另一个来源的数字替代。`RecentVisits.removeAll()` 供「清空最近访问」使用。
- 2026-12-11：已实现。`StorageUsage` / `StorageSource` / `StorageCategory` / `StorageReport`；`StorageUsageScanner(roots:categoryDirectories:)` 递归累加普通文件、跳过符号链接、未知文件归「其他」、缺失目录为 0、根不可读抛 `StorageScanError.rootUnreadable`；`StorageUsageProviding` + `StorageReportService` 用 task group 并发测量，失败来源保留 `.failed`、不回退；`RecentVisits.removeAll()` 清空并持久化。新增 12 项单测；`swift test` 60 项全通过。代码审查后补了多段目录键测试，并让单个文件读取失败只跳过该文件，不影响整次扫描。
