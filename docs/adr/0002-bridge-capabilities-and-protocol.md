# 桥采用请求/响应模型，首批只暴露两项能力

子应用需要原生能力时，通过桥发起异步调用并拿到结果。我们统一使用 `WKScriptMessageHandlerWithReply`，JS 侧 `postMessage` 返回 Promise，所有调用都可 `await`；单向调用（如打开外部链接）忽略返回值即可。首批只暴露两项能力：`open_external_link`（单向）与 `http_request`（请求/响应，用于绕过浏览器跨域限制）。剪贴板与系统分享不经过桥，改用网页自带 API，以缩小原生面。

## Considered Options

- 单向 `WKScriptMessageHandler` + `evaluateJavaScript` 回调、自行配对请求 id：更土、易错，放弃。
- 把剪贴板 / 系统分享也放进桥：网页已有等价 API，收益低、维护面大，放弃。

## Consequences

- 现有原型的单向 handler 需改为 `WithReply` 版本。
- `http_request` 不转发、不同步 WebView 的 cookie；认证由网页在 header 中自带；实现上关闭 URLSession 的自动 cookie 处理。
