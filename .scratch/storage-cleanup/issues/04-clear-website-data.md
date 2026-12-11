# 04: 清理网站数据

**What to build:** 实现两档清理：清除缓存（保留登录）与清除全部网站数据；确认、进度、完成提示、重新统计、手动重新加载当前页。最近访问的清理与网站数据分开。

**Blocked by:** 03

**Status:** ready-for-agent

- [ ] 缓存档类型：`WKWebsiteDataTypeDiskCache`、`MemoryCache`、`OfflineWebApplicationCache`、`FetchCache`、`ServiceWorkerRegistrations`
- [ ] 全部档：`WKWebsiteDataStore.allWebsiteDataTypes()`
- [ ] 使用 `WKWebsiteDataStore.default().removeData(ofTypes:modifiedSince:completionHandler:)`，`modifiedSince: .distantPast`；完成回调切回主线程
- [ ] 两档都先弹确认；确认文案写明后果；清理时显示进度并禁用按钮
- [ ] 完成后重新统计；显示「已完成」与「重新加载当前页」；**不自动重载**；无 web view 时按钮禁用
- [ ] 清除缓存保留 cookie / localStorage / IndexedDB / FileSystem；清除全部删除它们；最近访问始终保留
- [ ] 清除缓存导致 Service Worker 注销；下次联网加载子应用自动重注册；确认文案说明这一点
- [ ] 不新增 ADR；不改共享存储模型

## Comments

- 2026-12-11：由 `/grill-with-docs` 定案。`FetchCache` 的删除在 WebKit 里会连带清 Service Worker 注册，因此「清除缓存」会注销 SW；登录态仍保留。清理不可撤销，两档都要确认；清理后不自动重载，避免离线时把当前页刷没。
