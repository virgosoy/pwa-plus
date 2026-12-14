# pwa-plus 存储与清理 — Spec

Status: ready-for-agent

## Problem Statement

壳里跑着多个子应用。所有子应用共享 `virgosoy.github.io` 这一个 origin 的 `WKWebsiteDataStore.default()`。网站数据（cookie、localStorage、IndexedDB、Cache Storage、Service Worker 注册、HTTP 缓存）会持续增长。现在没有入口查看占用了多少，也没有入口清理。

需要：

- 看**网站数据**的**存储占用**。
- 需要时**清理**：腾空间但保留登录，或彻底重置。
- 不按子应用拆分——共享 origin 做不到，也会破坏共享登录。

## Solution

在壳里加一个「存储与清理」sheet：从地址栏行右侧齿轮进入；显示网站数据总量和分类；提供两档清理；单独提供「清空最近访问」。

测量提供两个编译变体：

- **D**（`PwaPlus`）：只扫描壳沙盒里的网站数据目录，只用公开 API。
- **A**（`PwaPlus-SPI`）：WebKit 私有 SPI 与目录扫描**同时显示**，两列对照；一方失败只让该列显示「不可用」，不替换、不回退。

## User Stories

1. 作为设备主人，我想从地址栏旁边的齿轮打开「存储与清理」，看到网站数据占用了多少磁盘空间。
2. 作为设备主人，我想看到总量和分类（HTTP 缓存 / 离线数据 / 本地数据 / 其他），知道空间主要被什么占用。
3. 作为设备主人，我想在 `PwaPlus-SPI` 构建里同时看到 WebKit 统计和目录扫描两个数字，知道两者是否一致。
4. 作为设备主人，如果一个统计来源不可用，我想看到该列显示「不可用」，而不是整页失败，也不是悄悄换成另一个数字。
5. 作为设备主人，我想在清理前看到明确的后果说明。
6. 作为设备主人，我想「清除缓存」保留登录态，只清 HTTP 缓存和离线数据。
7. 作为设备主人，我想「清除全部网站数据」退出所有子应用登录并清空本地数据。
8. 作为设备主人，我想清理后手动决定是否重新加载当前页，避免离线时把唯一能看的页面刷没。
9. 作为设备主人，我想单独清空最近访问，而不影响网站数据。
10. 作为子应用开发者，我想知道壳会整体清理网站数据，不能假设 localStorage / IndexedDB / 离线数据永久保留。

## Implementation Decisions

- **共享存储模型**：所有子应用共享 `WKWebsiteDataStore.default()`；WebKit 按 origin 存网站数据，不按相对路径拆分。因此「存储占用」是整体值，**清理也是整体操作**。不引入子应用存储隔离（与 ADR-0001、`.scratch/shell/spec.md` 的共享存储决定一致）。

- **构建变体（编译期选择，不做运行时开关）**：
  - `PwaPlus`（**D**）：`Debug` / `Release`；只启用目录扫描；不调用私有 API。ObjC 包装文件编译为返回 `nil` 的占位实现。
  - `PwaPlus-SPI`（**A**）：`DebugSPI` / `ReleaseSPI`；定义 `PWA_STORAGE_SPI` 编译条件；同时启用 WebKit SPI 与目录扫描；两个数字并排显示。
  - `ios/project.yml` 增加 `DebugSPI` / `ReleaseSPI` 配置、`SWIFT_ACTIVE_COMPILATION_CONDITIONS`、`GCC_PREPROCESSOR_DEFINITIONS`、`SWIFT_OBJC_BRIDGING_HEADER`，以及两个 scheme。
  - CI 构建两个 scheme，上传 `PwaPlus-unsigned.ipa`（D）与 `PwaPlus-SPI-unsigned.ipa`（A）。两个 IPA 使用同一 bundle ID；覆盖安装保留 App 数据。

- **入口**：地址栏行右侧加齿轮按钮（`gearshape`，无障碍标签「存储与清理」），点开底部 sheet。键盘弹出且地址栏未聚焦时，随顶部栏一起隐藏（沿用工单 10 规则）。

- **Sheet**：标题「存储与清理」；`.presentationDetents([.medium, .large])`；右上角「重新统计」（`arrow.clockwise`）与「完成」。分区：网站数据、壳自身数据、清理。

- **目录扫描（D 与 A 都启用）**：只读扫描 `Library/WebKit/WebsiteData` 与 `Library/Caches/WebKit`；只统计普通文件，跳过符号链接；按文件大小求和（不按磁盘块分配）。分类：
  - **HTTP 缓存**：`Caches/WebKit/NetworkCache`
  - **离线数据**：`Caches/WebKit/CacheStorage` + `Caches/WebKit/ServiceWorkers` + `Caches/WebKit/OfflineWebApplicationCache`
  - **本地数据**：`WebKit/WebsiteData/LocalStorage` + `IndexedDB` + `WebSQL` + `FileSystem`（存在时）
  - **其他**：两个根目录下未被以上目录覆盖的全部文件（含 Cookie、ResourceLoadStatistics、DeviceIdHashSalts 等）
  - **合计** = 两个根目录下全部文件大小之和。
  - 目录不存在 = 0；根目录不可读 → 该来源失败。
  - 路径来自 WebKit 源码，未由 Apple 文档化；真机验收确认 iOS 16.1.1 的布局。

- **WebKit SPI（仅 A）**：Objective-C 包装文件声明并调用 `_fetchDataRecordsOfTypes:withOptions:completionHandler:`，使用 `_WKWebsiteDataStoreFetchOptionComputeSizes`；读取每条记录的 `_dataSize`（`totalSize`、`sizeOfDataTypes:`）。分类口径：
  - **HTTP 缓存**：`DiskCache`
  - **离线数据**：`FetchCache` + `ServiceWorkerRegistrations` + `OfflineWebApplicationCache`
  - **本地数据**：`LocalStorage` + `IndexedDBDatabases` + `WebSQLDatabases` + `FileSystem`
  - **其他**：`totalSize` − 以上分类之和（含 `Cookies`、`SessionStorage`、`MemoryCache`、`ResourceLoadStatistics` 等）
  - 多条记录（多个 origin）时求和；当前壳只加载固定宿主。
  - 调用前用 `respondsToSelector:` 检查；不可用或失败返回 `nil`。包装文件在 D 构建里编译为返回 `nil` 的占位实现，不引用私有 API。
  - 私有 API 不受 Apple 支持；自签名、不分发，接受风险。SPI 失效时 A 构建仍显示目录扫描列，WebKit 列显示「不可用」。

- **报告模型与并发**：
  - `StorageSource`（`.webKit` / `.directoryScan`）、`StorageCategory`（`.httpCache` / `.offlineData` / `.localData` / `.other`）、`StorageUsage`（source、totalBytes、bytesByCategory）、`StorageReport`（各来源结果 + 已启用来源集合）。
  - `StorageUsageProviding`：`async throws` 返回 `StorageUsage`。
  - `StorageReportService`：并发测量所有已启用来源；**不做回退**。一个来源失败不影响另一个；报告保留失败状态。
  - 测量在后台执行；UI 为每个来源显示 spinner。

- **显示**：
  - D：一列「目录扫描」；A：两列「WebKit」/「目录扫描」。行：HTTP 缓存 / 离线数据 / 本地数据 / 其他 / 合计。
  - 来源失败：该列显示「不可用」；另一列保留。两边都失败：「无法统计」。清理按钮始终可用。
  - 数字**不加「约」**；列头就是统计方式。
  - 脚注：
    - A：「WebKit：WebKit 网站数据接口。目录扫描：累加 `Library/WebKit/WebsiteData` 与 `Library/Caches/WebKit` 下的文件大小。两者都是读取时的快照；口径不同，数值可能不同。『其他』包含 Cookie 等未单列的数据。」
    - D：「目录扫描：累加 `Library/WebKit/WebsiteData` 与 `Library/Caches/WebKit` 下的文件大小。数字为读取时的快照。『其他』包含 Cookie 等未单列的数据。」
  - 最近访问只显示条数，不显示字节。
  - 打开 sheet 时测量；「重新统计」重测；清理完成后重测。
  - 网站数据区提供「口径说明」入口（`NavigationLink`，始终可见），进入详情页解释：当前构建启用的来源、四类口径对照（WebKit 类型 vs 目录路径）、「其他」的兜底内容、离线数据差异（WebKit 不含 `CacheStorage`）、合计口径（WebKit 分类之和可能因口径/取整略高于合计，此时「其他」按 0 显示）以及读取时快照说明。只展示当前构建启用的来源；D 构建注明未启用 WebKit 测量。不改变表格数字与上述脚注。

- **清理**：
  - **清除缓存（保留登录）**：`WKWebsiteDataTypeDiskCache`、`MemoryCache`、`OfflineWebApplicationCache`、`FetchCache`、`ServiceWorkerRegistrations`。保留 `Cookies`、`LocalStorage`、`SessionStorage`、`IndexedDBDatabases`、`WebSQLDatabases`、`FileSystem` 等。
  - **清除全部网站数据**：`WKWebsiteDataStore.allWebsiteDataTypes()`。
  - 使用 `WKWebsiteDataStore.default().removeData(ofTypes:modifiedSince:completionHandler:)`，`modifiedSince: .distantPast`。
  - 两档都先弹确认；确认文案写明后果。清理时显示进度并禁用按钮；完成回调切回主线程。
  - **不自动重载**。完成后显示「已完成」和「重新加载当前页」按钮；点按钮才 `webView.reload()`。重新测量。
  - 「清除缓存」会因 `FetchCache` 连带注销 Service Worker；下次联网加载子应用会重新注册。登录态保留。
  - 「清除全部」退出所有子应用登录，删除本地数据与离线数据；最近访问保留（存在 `UserDefaults`，不属于网站数据）。

- **最近访问**：单独「清空最近访问」按钮 + 确认；只清 `UserDefaults` 里的列表，不动网站数据。`RecentVisits` 增加 `removeAll()`，保持纯逻辑与单测。

- **测试接缝**：
  - `ShellCore`：目录扫描器、报告模型、报告服务（注入假 `StorageUsageProviding`）；`RecentVisits.removeAll()`。
  - App 层：ObjC SPI 包装、沙盒路径映射、`WKWebsiteDataStore` 清理；不做单测，真机验收。
  - UI：手动验收。
  - A 构建的 Debug 配置支持启动参数 `-PWAStorageSimulateSPIUnavailable`，让 SPI 提供者返回 `nil`，用于验证「不可用」列（仅 `#if DEBUG`）。

- **文档**：更新 `docs/shell-restrictions.md` §1.3、`docs/sub-app-development.md`；术语见 `GLOSSARY.md`。

## Testing Decisions

- **好测试的标准**：只测外部行为；用最高接缝；不测实现细节。
- **`ShellCore` 单测**：
  - 目录扫描：临时目录树、已知文件大小；总量、四个分类、未知文件归入「其他」、目录缺失为 0、根目录不可读返回失败。
  - 报告服务：两个来源成功、WebKit 失败、扫描失败、两者失败、D 构建只启用扫描；验证失败**不会**替换成另一个来源的数字。
  - `RecentVisits.removeAll()`：清空并持久化。
- **App 层**：ObjC SPI 与 `WKWebsiteDataStore` 行为依赖 WebKit；不做单测，真机验收。
- **调试辅助**：`-PWAStorageSimulateSPIUnavailable`（仅 Debug）验证 WebKit 列「不可用」。
- **真机验收**：见工单 05。

## Out of Scope

- 按子应用清理、子应用存储隔离。
- 存储相关桥能力（子应用不能触发清理）。
- 自动重载。
- App 本体大小、设备剩余空间。
- 按 origin 选择清理；只清整个默认 store。
- 新 ADR（共享存储根决策在 ADR-0001；本功能按它执行）。
- 改变共享存储模型或登录模型。

## Further Notes

- 目标设备：iPhone 14 / iOS 16.1.1；个人自用、自签名，不经过 App Store 审核。
- 私有 SPI 风险：Apple 不文档化、不承诺保留；A 构建接受风险，SPI 失效只影响 WebKit 列。
- 目录布局来自 WebKit 源码，不是 Apple 文档；真机确认。
- 相关：`.scratch/shell/spec.md`、`docs/adr/0001-fixed-host-list-no-arbitrary-url.md`、`docs/adr/0003-offline-via-service-worker.md`、`docs/shell-restrictions.md`、`docs/sub-app-development.md`、`GLOSSARY.md`。
- 工单：`01-storage-usage-scanner`、`02-spi-measurement-provider`、`03-storage-sheet`、`04-clear-website-data`、`05-device-qa`。
