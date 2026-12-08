# 05: 桥骨架 + open_external_link

**What to build:** 把桥换成请求/响应模式（`WKScriptMessageHandlerWithReply`），网页侧调用返回 Promise、可 `await`；`ShellCore.handle` 负责按 `action` 分发；实现 `open_external_link`，让原生在 Safari 打开给定 URL；未知 `action` 以错误返回。附一个示例页面演示「特性检测 + 不在壳内时降级」。

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] 网页调用桥返回 Promise，可 `await`
- [ ] `open_external_link` 在 Safari 打开给定 URL
- [ ] 未知 `action` 以错误 reject
- [ ] 示例页面在普通浏览器中能降级（无 `window.webkit` 不抛错）
- [ ] `ShellCore.handle` 有单测：分发到正确能力、未知 action 报错
