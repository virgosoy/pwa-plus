# 请求：腾讯文档智能表格备份（HTTP MCP）— 壳侧支持

日期：2026-12-12
提出方：stock-app 子应用（`https://virgosoy.github.io/stock-app/`）
适用：pwa-plus 壳（WKWebView，iPhone 14 / iOS 16.1.1）
状态：已关闭（2026-12-12；用户此前已在壳内实测可行，本仓库不做壳侧改动）

## 背景

stock-app v1 需要把交易数据备份到腾讯文档智能表格。用户实测「HTTP 模式的 MCP 可以通过桥访问调用」，因此方案是：网页侧用 `http_request` 发 MCP JSON-RPC，腾讯文档作为备份目标。

## 已知事实（2026-12-11 调研）

- 官方端点：`https://docs.qq.com/openapi/mcp`（Streamable HTTP）。
- 认证：`Authorization: <token>`（也接受 Bearer 形式）；token 为腾讯文档空间级 MCP token，需超级会员，1 年有效。
- 浏览器直连不可行：端点不返回 CORS 头。
- 壳内可行：`http_request` 支持 POST、自定义 header、返回 `{status, headers, body}`；但桥是缓冲式，SSE 不关流会等到超时。
- 参考实现：`web/mcp/mcp-client.mjs` 的 `McpSession`（ADR-0004）已支持 modern/legacy、SSE 解析、`Mcp-Session-Id`。
- 智能表格工具（第三方整理）：`smartsheet.list_tables`、`list_fields`、`list_records`、`add_records`、`update_records` 等，需 `file_id` / `sheet_id`。
- token 是写权限凭证：只能运行时由用户输入并本地保存，绝不能进公开的 GitHub Pages 资源。

## 需要 pwa-plus 处理/确认

1. 用真实 token 在真机上跑通 `McpSession.connect()` + `tools/list`，记录：代际（modern/legacy）、协议版本、是否返回 SSE、是否发 `Mcp-Session-Id`。
2. 确认 `http_request` 的缓冲式返回能否稳定完成 `tools/call`；若服务端保持 SSE 流不关，评估给桥加增量/流式能力（`draft.md` 已有此条），或明确「需等超时」不可接受。
3. 确认 `McpSession` 可作为子应用复用的稳定模块（路径/接口/版本）；stock-app 倾向「vendor 一份固定版本」，避免跨仓库运行时依赖。
4. 在 `/pwa-plus/mcp/` 或新测试页给出一个最小复现：连接 → 列出工具 → 对测试智能表格 `add_records` / `list_records`，包含中文与日期字段。
5. 记录到 `docs/sub-app-development.md`：腾讯文档 MCP 的可用性、限制、token 处理、桌面浏览器不可用（CORS）。

## 验收标准

- 壳内真机：`tools/list` 成功；对测试表 `add_records` 写入一行，`list_records` 读回，中文正确。
- 桌面浏览器：明确失败（CORS），并记录降级方式（不阻塞 stock-app 本地记录/导出）。
- token 不出现在仓库、日志、页面源码或截图里。
- 失败时有可区分的错误（401/403/超时/SSE 未关闭/协议不兼容）。

## stock-app 侧的约定（不在本仓库实现）

- 端点、token、`file_id`、`sheet_id` 在 stock-app 设置页配置；token 只存本地。
- 备份写入策略：数据变更后 debounce + 手动「立即备份」；恢复走 `list_records` → 校验 → 整体替换。
- 若 pwa-plus 决定不提供模块，stock-app 将复制 `mcp-client.mjs` 并自行维护。

## 待补充

- 用户实测的脱敏请求/响应轨迹（去掉 token）：代际、头、SSE 帧、工具名与返回结构。
