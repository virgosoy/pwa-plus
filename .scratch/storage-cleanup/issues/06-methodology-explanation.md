# 06: 存储口径说明页

**What to build:** 在「存储与清理」sheet 的网站数据区增加「口径说明」入口，进入详情页解释各来源的分类口径、兜底「其他」、合计差异与快照性质；只展示当前构建启用的来源；不改表格数字与现有脚注。

**Blocked by:** 04

**Status:** ready-for-agent

- [x] 网站数据区新增「口径说明」入口（`NavigationLink`，静态说明，始终可见）
- [x] 详情页按当前构建启用的来源展示来源说明与四类口径对照；D 构建注明未启用 WebKit 测量
- [x] 解释离线数据差异（WebKit 不含 CacheStorage）、「其他」兜底、WebKit 分类之和可能高于合计时「其他」显示 0、读取时快照
- [x] 不改表格数字与现有脚注
- [x] 更新 `.scratch/storage-cleanup/spec.md`
- [ ] 真机 / 截图验收（待下次 CI 构建）

## Comments

- 2026-12-14：由 `/grilling` 定案。`StorageSheet` 网站数据区新增 `NavigationLink` 入口「口径说明」（`info.circle`），进入 `StorageMethodologyView`：只展示当前构建启用的来源（D 只列目录扫描并注明未启用 WebKit 测量）；按「来源 / HTTP 缓存 / 离线数据 / 本地数据 / 其他 / 合计」分节列出两边口径；说明离线数据差异（WebKit 不含 `CacheStorage`）、WebKit 分类之和可能略高于合计时「其他」显示 0、目录扫描「其他」的兜底内容与快照性质。表格数字与现有脚注未改；spec 已同步。App 文件 D / SPI parse 通过；待下次 CI 构建真机 / 截图验收。
