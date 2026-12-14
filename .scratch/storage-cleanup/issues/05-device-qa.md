# 05: 存储与清理真机验收

**What to build:** 在 iPhone 14 / iOS 16.1.1 上验收 D / A 两个构建、统计显示、清理语义、最近访问与离线行为。

**Blocked by:** 03, 04

**Status:** ready-for-human

- [ ] CI 构建两个 scheme，产物可下载：`PwaPlus-unsigned.ipa`（D）、`PwaPlus-SPI-unsigned.ipa`（A）
- [ ] D：打开 sheet，目录扫描总量 > 0；四类合理；数字与预期一致
- [ ] A：两列都出现；WebKit 与目录扫描数值合理；差异有脚注解释；`-PWAStorageSimulateSPIUnavailable` 下 WebKit 列显示「不可用」，扫描列仍在
- [ ] 打开 a / b / sw 子应用制造数据，重新统计后数字变化
- [ ] 清除缓存：HTTP / 离线缓存下降；登录态（cookie / localStorage 计数）保留；SW 注销后在联网加载时重新注册
- [ ] 清除全部：登录态清空；localStorage / IndexedDB / 缓存清空；最近访问保留
- [ ] 「清空最近访问」只清列表，网站数据不变
- [ ] 离线：清除缓存后点「重新加载当前页」失败可接受；不崩溃；恢复网络后正常
- [ ] 大数据（50 MB 级别）统计不卡 UI；spinner 正常
- [ ] 目录缺失 / 两个来源都不可用：显示 0 或「无法统计」；清理按钮可用
- [ ] 两个 IPA 同 bundle ID；覆盖安装保留数据；iLoader 重签 / 安装均成功
- [x] 顺带验证 charset 解码：打开 `/pwa-plus/charset/`，四个用例（新浪 GB18030 / 腾讯 GBK / 腾讯 UTF-8 JSON / PNG 拒绝）全部 ✅（2026-12-14，A/ReleaseSPI e656812）

## Device QA（iPhone 14 / iOS 16.1.1）

1. 用 CI 的 D 产物安装，打开「存储与清理」，记录总量与四类。
2. 打开 a / b / sw，制造 localStorage 与 SW 缓存，重新统计，确认数字变化。
3. 清除缓存，确认登录态保留、SW 注销；联网重新打开子应用，确认 SW 重新注册。
4. 清除全部，确认登录态与本地数据清空、最近访问保留。
5. 用 CI 的 A 产物覆盖安装（同 bundle ID），确认数据保留；打开 sheet，确认两列。
6. 用 `-PWAStorageSimulateSPIUnavailable` 启动 A 构建，确认 WebKit 列「不可用」、扫描列仍在。
7. 离线状态下清理并尝试「重新加载当前页」，记录失败表现；恢复网络后再试。
8. 制造 50 MB 级别的网站数据，确认统计期间 UI 可操作、spinner 正常。
9. 打开 `/pwa-plus/charset/`，依次运行四个用例，确认全部 ✅；记录失败时的 status / 错误信息。

## Comments

- 2026-12-11：由 `/grill-with-docs` 定案。验收覆盖两个构建、两列显示、两档清理、最近访问、离线与大数据。目录路径来自 WebKit 源码，未文档化；本工单负责在目标系统上确认。
