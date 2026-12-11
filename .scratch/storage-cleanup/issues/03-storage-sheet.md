# 03: 存储与清理 sheet

**What to build:** 地址栏行加齿轮入口，打开「存储与清理」sheet；展示 D 的一列目录扫描或 A 的两列对照表；处理来源不可用；显示最近访问条数与清空入口；后台统计与重新统计。

**Blocked by:** 01, 02

**Status:** ready-for-agent

- [x] 地址栏行右侧齿轮（`gearshape`，无障碍标签「存储与清理」）；随顶部栏在输入时隐藏
- [x] sheet 标题「存储与清理」，medium / large detents；右上角「重新统计」与「完成」
- [x] 网站数据区：D 一列「目录扫描」；A 两列「WebKit」/「目录扫描」；行 = HTTP 缓存 / 离线数据 / 本地数据 / 其他 / 合计
- [x] 来源失败：该列显示「不可用」；另一列保留；两边失败：「无法统计」；清理按钮仍可用
- [x] 后台测量；每个来源显示 spinner；打开 sheet 时测量；「重新统计」重测；清理后重测
- [x] 数字不加「约」；列头即统计方式；脚注按 D / A 显示取数逻辑与「读取时的快照」说明
- [x] 壳自身数据区：最近访问 N 条 +「清空最近访问」；独立确认，只清列表，不动网站数据
- [x] 清理区：两个按钮占位（「清除缓存（保留登录）」/「清除全部网站数据」），具体行为在 04 接入；按钮在 04 完成前可禁用
- [ ] 不改 `ShellCore` 的既有 API；手动 UI 验收

## Comments

- 2026-12-11：由 `/grill-with-docs` 定案。入口用地址栏行齿轮，底栏保持 4 个等宽导航键。A 的两列对照表同时显示 WebKit 与目录扫描；一方失败只影响该列，不替换。脚注不再写「约」，而是说明取数逻辑与快照性质。最近访问只显示条数；「清空最近访问」与网站数据清理分开。
- 2026-12-11：已实现。`ShellView` 地址栏行加齿轮（`gearshape`，无障碍标签「存储与清理」），随顶部栏隐藏；`.sheet` 挂 `StorageSheet`，`presentationDetents([.medium, .large])`。新增 `StorageSheetModel`：按 `StorageProviders.enabledSources` 逐来源记 `measuring` / `usage` / `unavailable`，测量在后台完成、结果回主线程；失败来源不借用另一列数字；全部失败时显示「无法统计」。新增 `StorageSheet`：网站数据表格（D 一列 / A 两列）、来源失败列显示「不可用」、每列测量时显示 spinner、脚注按 D / A 区分；壳自身数据区显示最近访问条数与独立确认的「清空最近访问」；清理区两按钮暂禁用占位。`RecentVisitsModel.removeAll()` 清空列表并持久化。`StorageProviders` 暴露 `enabledSources` 供展示与测量共用。未改 `ShellCore` 既有 API；App 层文件 `swift -frontend -parse`（含 `PWA_STORAGE_SPI`）通过，`swift test` 60 项全过。本机无 Xcode，UI 行为与真机验收待 CI 构建 / 工单 05。
