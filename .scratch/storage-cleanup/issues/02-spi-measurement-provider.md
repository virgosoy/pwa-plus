# 02: WebKit SPI 与构建变体

**What to build:** 增加 `PwaPlus-SPI` 构建变体：ObjC 包装文件调用 WebKit 私有 SPI 取得网站数据大小；bridging header 暴露给 Swift；`project.yml` 增加两个 SPI config 与两个 scheme；CI 构建 D / A 两个 IPA。SPI 不可用时返回 `nil`，不替换目录扫描。

**Blocked by:** 01

**Status:** ready-for-agent

- [x] `ios/App/WebsiteDataSizeReader.h/.m`：声明 `_fetchDataRecordsOfTypes:withOptions:completionHandler:`，调用前 `respondsToSelector:` 守卫；使用 `_WKWebsiteDataStoreFetchOptionComputeSizes`；读取每条记录的 `_dataSize`（`totalSize` / `sizeOfDataTypes:`）；返回总量 + 按类型字节数
- [x] D 构建的 ObjC 实现用 `#if PWA_STORAGE_SPI` 编译为返回 `nil` 的占位实现；不引用私有 API
- [x] `ios/App/PwaPlus-Bridging-Header.h`；`project.yml` 设置 `SWIFT_OBJC_BRIDGING_HEADER: App/PwaPlus-Bridging-Header.h`
- [x] `project.yml` 增加 `DebugSPI` / `ReleaseSPI`；SPI config 设置 `SWIFT_ACTIVE_COMPILATION_CONDITIONS` 与 `GCC_PREPROCESSOR_DEFINITIONS`
- [x] schemes：`PwaPlus`（D，`Debug` / `Release`）与 `PwaPlus-SPI`（A，`DebugSPI` / `ReleaseSPI`）
- [x] Swift `WebKitStorageUsageProvider`（仅 `#if PWA_STORAGE_SPI`）：把 SPI 结果映射到四个分类；`DirectoryStorageUsageProvider`：映射沙盒路径并调用 01 的扫描器
- [x] D 构建组合只启用目录扫描；A 构建同时启用两个来源；**不使用回退**
- [x] A 构建的 Debug 支持启动参数 `-PWAStorageSimulateSPIUnavailable`，让 SPI 提供者返回 `nil`（仅 `#if DEBUG`）
- [x] CI 构建两个 scheme，上传 `PwaPlus-unsigned.ipa`（D）与 `PwaPlus-SPI-unsigned.ipa`（A）；两个 app 的 zh-Hans 检查通过
- [ ] 不改变 `ShellCore` 的平台依赖；`swift test` 与 `xcodebuild` 通过

## Comments

- 2026-12-11：由 `/grill-with-docs` 定案。A 是「同时显示」，不是回退：SPI 失败只让 WebKit 列显示「不可用」，目录扫描列照常显示。私有 API 风险已知：自签名、不分发，接受风险；`respondsToSelector:` 守卫保证 SPI 消失时 App 不崩。两个 IPA 使用同一 bundle ID，覆盖安装保留 App 数据。
- 2026-12-11：已实现。新增 `WebsiteDataSizeReader.h/.m`：SPI 构建用 `_fetchDataRecordsOfTypes:withOptions:` + `_WKWebsiteDataStoreFetchOptionComputeSizes`，按每条记录自己的 `dataTypes` 逐类型读 `_dataSize`（`totalSize` / `sizeOfDataTypes:`），任一记录缺尺寸即返回 `nil`；D 构建编译为 `completion(nil)` 占位且不引用私有 API。新增 bridging header；`project.yml` 增加 `DebugSPI` / `ReleaseSPI`（定义 `PWA_STORAGE_SPI`）与 `PwaPlus-SPI` scheme。新增 `DirectoryStorageUsageProvider`（两个沙盒根目录 + 八条分类键）、`WebKitStorageUsageProvider`（四类映射 + Debug 启动参数 `-PWAStorageSimulateSPIUnavailable`）、`StorageProviders`（D 只注入目录扫描，A 两者并存，无回退）。CI 构建两个 scheme、双 app 检查 zh-Hans、上传 `PwaPlus-unsigned.ipa` 与 `PwaPlus-SPI-unsigned.ipa`。`swift test` 60 项通过；App Swift 文件在 D 与 SPI+Debug 两种条件下 `swift -frontend -parse` 通过。本机无 Xcode，`xcodebuild` 与 CI 产物待 push 后由 CI 验证（最后一项暂未勾选）。
