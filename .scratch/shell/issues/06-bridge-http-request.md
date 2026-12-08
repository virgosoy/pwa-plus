# 06: http_request 桥能力

**What to build:** 实现 `http_request`：原生用 URLSession 发请求（关闭自动 cookie），支持 GET/POST、自定义 headers、文本 body、timeout；返回 status、headers、文本 body；失败或超时以错误 reject。认证由网页在 header 中自带；桥不转发、不同步 cookie。HTTP 通过注入的 `HTTPClient` 协议发请求，便于用假实现单测。

**Blocked by:** 05

**Status:** ready-for-agent

- [ ] 网页经桥发 GET/POST 到不带 CORS 头的接口，能拿到数据
- [ ] 支持自定义 headers（含 token）、文本 body、timeout
- [ ] 返回 status / headers / 文本 body；失败或超时 reject
- [ ] 不转发、不同步 cookie（URLSession 关闭自动 cookie）
- [ ] `ShellCore.handle` + 假 `HTTPClient` 的单测覆盖：请求构造、响应映射、错误
