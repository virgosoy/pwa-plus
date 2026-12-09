# 06: http_request 桥能力

**What to build:** 实现 `http_request`：原生用 URLSession 发请求（关闭自动 cookie），支持 GET/POST、自定义 headers、文本 body、timeout；返回 status、headers、文本 body；失败或超时以错误 reject。认证由网页在 header 中自带；桥不转发、不同步 cookie。HTTP 通过注入的 `HTTPClient` 协议发请求，便于用假实现单测。

**Blocked by:** 05

**Status:** ready-for-agent

- [x] 网页经桥发 GET/POST 到不带 CORS 头的接口，能拿到数据
- [x] 支持自定义 headers（含 token）、文本 body、timeout
- [x] 返回 status / headers / 文本 body；失败或超时 reject
- [x] 不转发、不同步 cookie（URLSession 关闭自动 cookie）
- [x] `ShellCore.handle` + 假 `HTTPClient` 的单测覆盖：请求构造、响应映射、错误

## Comments

- 2026-12-09：`http_request` 已实现。
  - `ios/ShellCore/Sources/ShellCore/HTTPClient.swift`：`HTTPRequest`（GET/POST、URL、headers、文本 body、timeout 秒）、`HTTPResponse`（status/headers/文本 body）与注入的 `HTTPClient` 协议。
  - `ios/ShellCore/Sources/ShellCore/Bridge.swift`：`handle` 分发 `http_request`；解析并校验 `{ method?, url, headers?, body?, timeout? }`（`method` 默认 GET、只允许 GET/POST；`timeout` 为毫秒，默认 30000；非法 payload 报 `invalidPayload`），返回 `.response`；适配器缺失报 `capabilityUnavailable`，客户端失败/超时包装为 `httpRequestFailed` reject。`open_external_link` 与 `http_request` 共用绝对 http(s) URL 校验。
  - `ios/App/URLSessionHTTPClient.swift`：ephemeral `URLSession`，关闭 cookie 存储与自动处理（不转发、不同步 cookie）、关闭缓存；响应 body 严格按 UTF-8 解码，非 UTF-8/二进制或非 HTTP 响应以错误 reject。
  - `ios/App/ShellWebView.swift`：注入 `URLSessionHTTPClient`，把 `.response` 映射为 `{ status, headers, body }` 回给网页 Promise。
  - `web/bridge/` 示例页新增 GET/POST 演示（自定义 header、JSON body、15s timeout），壳外降级为 `fetch`；目录页与 `docs/sub-app-development.md`、`docs/shell-restrictions.md` 已同步（含「4xx/5xx 也 resolve、调用方检查 status」「body 为 UTF-8 文本」「HTTPS 才实际可用」）。
  - 新增 14 个 `BridgeTests`（请求构造、默认值与消息体分发、URL/method/headers/body/timeout 校验、capabilityUnavailable、4xx 映射、网络失败与 `URLError.timedOut` reject）；本地 48 个用例全过。本机无 iOS SDK，App 源文件以 `swiftc -parse` 校验。
  - 待真机验证：通过桥请求一个无 CORS 头的接口并拿到数据（GET 与 POST），以及真机上的超时/失败 reject。
- 2026-12-09：真机验证（iPhone 14 / iOS 16.1.1，07 冒烟同一次运行）：GET `https://www.baidu.com/`（无 CORS 头）status 200 拿到 HTML；默认镜像 GET/POST 均 200（GET 回显 `X-Demo`，POST 回显 JSON body）；`https://nonexistent.invalid/` 网络失败 reject。
  - 超时步骤的异常已查实为镜像行为：`/delay/20` 被截到约 10.2s，短于页面 15s 超时，所以显示「完成」；手册已改用不可路由的 `https://192.0.2.1/` 触发超时，`URLError.timedOut` 另有单测覆盖。
  - 第 1 项当时未勾：GET 到无 CORS 站点已验，POST 是在带 CORS 头的镜像上验的；把 URL 改成 `https://www.baidu.com/` 再点一次 POST 即可严格覆盖该条。其余 4 项已勾。
- 2026-12-09：补测通过：桥页面把 URL 改成 `https://www.baidu.com/`（无 CORS 头）点 POST，成功拿到 status 与响应数据。勾选第 1 项，本工单 5 项全部完成。
