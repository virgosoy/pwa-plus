# 04: 清理网站数据

**What to build:** 实现两档清理：清除缓存（保留登录）与清除全部网站数据；确认、进度、完成提示、重新统计、手动重新加载当前页。最近访问的清理与网站数据分开。

**Blocked by:** 03

**Status:** ready-for-agent

- [x] 缓存档类型：`WKWebsiteDataTypeDiskCache`、`MemoryCache`、`OfflineWebApplicationCache`、`FetchCache`、`ServiceWorkerRegistrations`
- [x] 全部档：`WKWebsiteDataStore.allWebsiteDataTypes()`
- [x] 使用 `WKWebsiteDataStore.default().removeData(ofTypes:modifiedSince:completionHandler:)`，`modifiedSince: .distantPast`；完成回调切回主线程
- [x] 两档都先弹确认；确认文案写明后果；清理时显示进度并禁用按钮
- [x] 完成后重新统计；显示「已完成」与「重新加载当前页」；**不自动重载**；无 web view 时按钮禁用
- [x] 清除缓存保留 cookie / localStorage / IndexedDB / FileSystem；清除全部删除它们；最近访问始终保留
- [x] 清除缓存导致 Service Worker 注销；下次联网加载子应用自动重注册；确认文案说明这一点
- [x] 不新增 ADR；不改共享存储模型

## Comments

- 2026-12-11：由 `/grill-with-docs` 定案。`FetchCache` 的删除在 WebKit 里会连带清 Service Worker 注册，因此「清除缓存」会注销 SW；登录态仍保留。清理不可撤销，两档都要确认；清理后不自动重载，避免离线时把当前页刷没。

- 2026-12-12：已实现。新增 `WebsiteDataCleaner`：`WebsiteDataCleanupTier` 定义两档类型集合（缓存档为 `DiskCache` / `MemoryCache` / `OfflineWebApplicationCache` / `FetchCache` / `ServiceWorkerRegistrations`；全部档取 `allWebsiteDataTypes()`），`removeData(ofTypes:modifiedSince: .distantPast)` 的完成回调经 `DispatchQueue.main` 恢复。`StorageSheetModel` 新增 `CleanupState`（idle / clearing / finished）：清理前先等正在进行的测量结束，清理完成后重测，并在清理期间忽略重复触发；重测后保留「已完成」状态。`StorageSheet` 两档各弹确认（文案写明保留项、SW 注销与不可撤销），清理时显示 spinner 并禁用清理按钮与「重新统计」，完成后显示「已完成」与「重新加载当前页」；不自动重载，按钮直接观察 `ShellWebController`，web view 拆除时 `detach` 把 `canReload` 置回 false 并禁用按钮。清理期间 `measure()` 不再启动新测量，保证清理后的重测一定是新结果。清除最近访问仍独立。未改 `ShellCore` 存储模型、未新增 ADR。App 文件在 D / SPI 两种条件下 `swift -frontend -parse` 通过，`swift test` 60 项全过；清理语义与 UI 待工单 05 真机验收。
