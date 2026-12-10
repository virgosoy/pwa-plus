# 网页侧承担 MCP 客户端，桥保持两项能力

日期：2026-12-10
状态：Accepted

## Context

要在一个「子应用」里测试「桥」调用 MCP。MCP 的 Streamable HTTP 传输有两种代际：

- **modern**（`2026-07-28`）：没有 `initialize`、没有会话。每个请求在 `_meta` 里带版本/能力，HTTP 头带 `MCP-Protocol-Version`、`Mcp-Method`、`Mcp-Name`。
- **legacy**（`2025-11-25`）：`initialize` 握手 + `Mcp-Session-Id` 会话。

桥当前只有 `open_external_link` 与 `http_request`（ADR-0002）。`http_request` 是缓冲式的：等响应体完整结束才返回，返回 status / headers / body 文本。它支持 POST、自定义 header 和超时。

## Decision

1. **MCP 客户端放在网页侧。** 页面把 JSON-RPC 请求交给 `http_request` 发送，自己处理代际、头、会话、SSE 解析和错误。桥不新增 MCP action。
2. **同时支持 modern 与 legacy。** 自动探测先发 modern 的 `server/discover`；按 4xx 响应体区分 modern 错误与 legacy，失败再走 `initialize`。页面也允许手动指定代际。
3. **响应同时支持 `application/json` 与 `text/event-stream`。** 桥缓冲整个 body，页面按 SSE 帧解析并匹配 JSON-RPC id。流在最终响应后关闭时可用；不关闭时由超时兜底。
4. **支持 `x-mcp-header`。** 从工具 `inputSchema` 取值生成 `Mcp-Param-*`；非 ASCII 值用 Base64 sentinel。不合规的工具在页面里列出并拒绝。
5. **不做 GET 事件流、`subscriptions/listen`、2024-11-05 的旧 HTTP+SSE、会话 DELETE。** 它们不影响 `server/discover` / `initialize` / `tools/list` / `tools/call`。
6. **不改原生。** `http://` 仍受 ATS 限制；要连内网明文端点，需要壳的 Info.plist 加 ATS 例外并重签。

## Consequences

- 桥保持小；MCP 的协议演进由网页承担，改页面即可，不用重签。
- 缓冲式桥的代价：服务端若在最终响应后不关闭 SSE 流，调用会等到超时。桥的 `timeout` 是 URLSession 的空闲超时，会被 keepalive 重置；网页侧额外用 `Promise.race` 做墙钟超时，避免流一直不关时页面卡死。页面把这种情况报成 `no-response` 或 `timeout`。给桥加流式能力记录在 `draft.md` 的「后续想法」，等真机需要时再评估。
- 桌面浏览器用 `fetch` 降级，CORS/Origin 可能失败；这本身是「为什么需要桥」的对照。
- 测试用 `node --test` 覆盖纯逻辑（请求构造、SSE 解析、代际判定、`x-mcp-header`、会话）；页面只做 DOM 与桥适配。
- 这个页面是测试工具，不是通用 MCP SDK；不保证覆盖 MRTR、采样、elicitation、资源订阅等能力。

## References

- ADR-0002：桥的能力与协议
- MCP `2026-07-28`：Streamable HTTP、Versioning、Discovery
- MCP `2025-11-25`：Streamable HTTP
- `draft.md`：给桥加流式能力（未排期）
