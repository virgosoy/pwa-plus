# pwa-plus 壳限制清单

> 单一入口：壳当前强制的限制、原因、放开方式，以及对应的记录位置。
> 最后核对：2026-12-12（工单 01/02 真机验收通过；03/04 已实现，待真机验收）。适用设备：iPhone 14 / iOS 16.1.1。
> 本文件是索引；与 ADR / spec / 代码冲突时，以它们为准（顺序：ADR → spec → 代码+测试）。

## 1. 平台层（iOS / WebKit）

### 1.1 固定宿主与 App-Bound Domains

- 当前唯一注册域：`virgosoy.github.io`。
- 约束：最多 10 个注册域；不能通配；编译时写死；运行时不能扩展。加/换域要重编译、重签、重装。
- 原因：WKWebView 默认不支持 Service Worker；App-Bound Domains（`WKAppBoundDomains` + `limitsNavigationsToAppBoundDomains = true`）是公开途径。受限模式下 JS 注入、自定义样式表、cookie 操作、message handler 只对 app-bound 域放行。
- 不受限的部分：同一注册域下的**子路径**可在运行时变化；新增子应用 = 新增子路径，不需要重编译/重签。
- 记录：`docs/adr/0001-fixed-host-list-no-arbitrary-url.md`、`docs/research/pwa-plus-technical-facts.md` §4.2、`.scratch/shell/spec.md`、`ios/project.yml`、`ios/ShellCore/Sources/ShellCore/ShellCore.swift`。

### 1.2 导航

- 壳内只允许导航到固定宿主（HTTPS）。
- 外域导航被拦有两层：WebKit 的 App-Bound 限制 + 壳的 `WKNavigationDelegate` 白名单。
- 「不跳 Safari」不是 iOS 自动行为：WKWebView 默认不会自己打开 Safari，普通导航也不会调用 `UIApplication.open`；只有网页通过桥的 `open_external_link`（已实现，见 1.5）主动请求时，壳才用 Safari 打开。
- 同域链接在壳内正常跳转。
- 「返回」在同一 WKWebView 的 back-forward list 内移动（无返回项时禁用）；「刷新」重新加载当前页，预期仍由 Service Worker 拦截请求（工单 03 真机验证后确认）。
- 记录：`docs/adr/0001-...`、`docs/adr/0002-bridge-capabilities-and-protocol.md`、`.scratch/shell/spec.md`、`ios/App/ShellWebView.swift`、`ios/App/ShellWebController.swift`。

### 1.3 存储

- 所有子应用共享 `WKWebsiteDataStore.default()`；cookie/localStorage 共享，不做隔离。
- 壳提供「存储与清理」：查看网站数据占用并整体清理，不按子应用拆分。
- 两个编译变体：`PwaPlus`（D，只扫描沙盒目录，公开 API）与 `PwaPlus-SPI`（A，WebKit 私有 SPI 与目录扫描并排显示）。SPI 不可用时只让 WebKit 列显示「不可用」，不替换目录扫描。
- 两档清理，均先确认、不可撤销：**清除缓存（保留登录）** 删除 HTTP / 内存 / 离线缓存与 Service Worker 注册，保留 Cookie、localStorage、IndexedDB、FileSystem；Service Worker 会注销，下次联网加载子应用时自动重新注册。**清除全部网站数据** 删除 `allWebsiteDataTypes()`，所有子应用退出登录。最近访问存在 `UserDefaults`，两档都不影响。
- 清理后不自动重载；用户手动点「重新加载当前页」。
- 记录：`.scratch/shell/spec.md`、`.scratch/storage-cleanup/spec.md`、`ios/App/WebsiteDataSizeReader.h`、`ios/App/WebsiteDataSizeReader.m`、`ios/App/DirectoryStorageUsageProvider.swift`、`ios/App/WebKitStorageUsageProvider.swift`、`ios/App/StorageProviders.swift`、`ios/App/WebsiteDataCleaner.swift`、`ios/App/SettingsSheet.swift`、`ios/project.yml`。

### 1.4 离线

- 由子应用自己的 Service Worker 提供；壳不下载、不缓存、不预取。
- iOS 可能驱逐 SW 缓存，离线不是绝对保证；联网后可自愈。
- 记录：`docs/adr/0003-offline-via-service-worker.md`、`.scratch/shell/spec.md`。

### 1.5 桥

- 网页通过 `window.webkit.messageHandlers.native.postMessage({ action, payload })` 调用；原生注册 `WKScriptMessageHandlerWithReply`，调用返回 Promise，可 `await`。
- 当前能力：
  - `open_external_link` —— 仅接受绝对 http(s) URL，用系统处理器（Safari）打开。
  - `http_request` —— 原生 URLSession 代发 GET/POST，支持自定义 headers、文本 body 与 timeout（毫秒，默认 30000）；返回 `{ status, headers, body }`（文本，按响应 `Content-Type` 的 charset 解码，支持 UTF-8 / GB18030 / GBK / GB2312 / Big5，缺省或未知回退 UTF-8）。任何 HTTP 响应（含 4xx/5xx）都 resolve，调用方自行检查 `status`；网络失败或超时以错误 reject。不转发、不同步 cookie（会话关闭 cookie 存储与自动处理），也不使用本地 HTTP 缓存。
- 未知 `action` 以错误 reject。
- 桥只对固定宿主（app-bound 域）可用；普通浏览器中 `window.webkit` 不存在，网页需特性检测并降级。
- 记录：`docs/adr/0002-bridge-capabilities-and-protocol.md`、`ios/ShellCore/Sources/ShellCore/Bridge.swift`、`ios/ShellCore/Sources/ShellCore/HTTPClient.swift`、`ios/ShellCore/Sources/ShellCore/HTTPTextEncoding.swift`、`ios/App/ShellWebView.swift`、`ios/App/SafariExternalLinkOpener.swift`、`ios/App/URLSessionHTTPClient.swift`、`web/bridge/`、`web/charset/`。

## 2. 地址栏输入规则（`ShellCore.resolvePath`）

精确规则以 `ios/ShellCore/Sources/ShellCore/ShellCore.swift` 与 `ios/ShellCore/Tests/ShellCoreTests/ResolvePathTests.swift` 为准（23 个用例）。

### 2.1 拒绝

| 输入 | 结果（`PathError`） |
|---|---|
| 空或纯空白 | `.emptyInput` |
| 外域绝对 URL（`https://example.com/...`） | `.externalHost` |
| 协议相对 URL（`//example.com/...`） | `.externalHost` |
| userinfo 伪装（`https://virgosoy.github.io@evil.example/...`） | `.externalHost` |
| 非 HTTPS scheme（`http://`、`javascript:` 等） | `.unsupportedScheme` |
| `.` / `..` 段，含百分号编码（`%2e%2e`） | `.pathTraversal` |
| 反斜杠、控制字符、编码后的 `/` 或 `\`、无法解析的输入 | `.invalidInput` |

### 2.2 允许

- 多段路径：`/pwa-plus/a/b`
- 查询参数 / fragment：`/pwa-plus/a?x=1`、`/pwa-plus/a#section`
- 不带前导 `/`：`pwa-plus/a`
- 同宿主绝对 URL：`https://virgosoy.github.io/pwa-plus/a`
- 站点根 `/`（是否当作子应用由调用方决定）

### 2.3 提示文案

错误提示来自 `PathError.errorDescription`，例如：

- 「只允许打开固定宿主 virgosoy.github.io，不能打开 …」
- 「请输入相对路径，例如 /pwa-plus/a」
- 「路径中不能包含 . 或 .. 段」
- 「只支持 HTTPS 地址，不支持 …」

## 3. 哪些可以放开，以及代价

| 想放开 | 能否 | 做法 / 代价 |
|---|---|---|
| 多一个注册域 | 能 | 编译期加进 `WKAppBoundDomains`；占 10 个名额之一；重编译/重签；该域的 SW 与桥仍正常。 |
| 外链在 Safari 打开 | 能 | 用桥的 `open_external_link`（工单 05），**不要**放开壳内导航。 |
| 空输入 | 能 | 改成重载/回默认页等 UI 行为；无平台代价。 |
| 外域绝对 URL | 部分 | 可以「提示 + 提供在 Safari 打开」；直接让壳加载仍会被 App-Bound 拦。 |
| `..` 路径 | 技术上能 | URL 会规范化，但没有正当用途，可能从 `/pwa-plus/a` 跳到站点其他路径；不建议。 |
| `http://` | 实际不行 | iOS ATS 默认拦明文；当前没有配置例外；保持 HTTPS。 |
| `javascript:` 等 scheme | 不建议 | 地址栏导航没有正常用途，且有安全风险；保持拒绝。 |
| 运行时任意宿主 / 用户可配 server URL | 不行 | 会失去 App-Bound，SW 离线与桥的能力/安全性随之丢失。 |
| 自定义域名 / 第三方 host | 能 | 编译期加入 App-Bound 清单；重编译/重签；每个注册域占 1/10。 |

## 4. 改动指引

- **新增或更换宿主**：同时修改 `ios/project.yml` 的 `WKAppBoundDomains` 和 `ShellCore.fixedHost`，更新 `ResolvePathTests` 与本文件；重编译、重签、重装。
- **修改输入规则**：修改 `ShellCore.resolvePath` + `ResolvePathTests` + 本文件；运行 `swift test`。若改变产品行为，同步更新 `.scratch/shell/spec.md`、相关工单和 `docs/sub-app-development.md`。
- **新增原生能力**：走桥，按 ADR-0002；不要靠放开导航实现。
- **签名**：v1 用 iLoader，免费账号 7 天 / 3 app；到期重签。TrollStore 后续再评估。

## 5. 记录位置

- 决策：`docs/adr/0001-fixed-host-list-no-arbitrary-url.md`、`0002-bridge-capabilities-and-protocol.md`、`0003-offline-via-service-worker.md`
- 产品规则：`.scratch/shell/spec.md`、`.scratch/storage-cleanup/spec.md`、`.scratch/bridge-charset/spec.md`
- 术语：`GLOSSARY.md`
- 平台事实：`docs/research/pwa-plus-technical-facts.md`
- 子应用交接：`docs/sub-app-development.md`
- 实现：`ios/project.yml`、`ios/App/ShellView.swift`、`ios/App/ShellWebView.swift`、`ios/App/ShellWebController.swift`、`ios/App/RecentVisitsModel.swift`、`ios/App/SafariExternalLinkOpener.swift`、`ios/App/URLSessionHTTPClient.swift`、`ios/App/WebsiteDataSizeReader.h`、`ios/App/WebsiteDataSizeReader.m`、`ios/App/DirectoryStorageUsageProvider.swift`、`ios/App/WebKitStorageUsageProvider.swift`、`ios/App/StorageProviders.swift`、`ios/ShellCore/Sources/ShellCore/ShellCore.swift`、`ios/ShellCore/Sources/ShellCore/RecentVisits.swift`、`ios/ShellCore/Sources/ShellCore/Bridge.swift`、`ios/ShellCore/Sources/ShellCore/HTTPClient.swift`、`ios/ShellCore/Sources/ShellCore/HTTPTextEncoding.swift`、`ios/ShellCore/Sources/ShellCore/StorageUsage.swift`、`ios/ShellCore/Sources/ShellCore/StorageUsageScanner.swift`、`ios/ShellCore/Sources/ShellCore/StorageReport.swift`、`ios/ShellCore/Sources/ShellCore/StorageReportService.swift`
- 可执行规格：`ios/ShellCore/Tests/ShellCoreTests/ResolvePathTests.swift`、`ios/ShellCore/Tests/ShellCoreTests/RecentVisitsTests.swift`、`ios/ShellCore/Tests/ShellCoreTests/BridgeTests.swift`、`ios/ShellCore/Tests/ShellCoreTests/HTTPTextEncodingTests.swift`
- 离线自检页：`web/sw/`；桥示例页：`web/bridge/`；字符集验收页：`web/charset/`
- 验收与故障：`.scratch/shell/issues/`、`.scratch/storage-cleanup/issues/`、`.scratch/bridge-charset/issues/`、`docs/setup/ios-install-paths.md`、`docs/setup/troubleshooting.md`
