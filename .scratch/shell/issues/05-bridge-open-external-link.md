# 05: 桥骨架 + open_external_link

**What to build:** 把桥换成请求/响应模式（`WKScriptMessageHandlerWithReply`），网页侧调用返回 Promise、可 `await`；`ShellCore.handle` 负责按 `action` 分发；实现 `open_external_link`，让原生在 Safari 打开给定 URL；未知 `action` 以错误返回。附一个示例页面演示「特性检测 + 不在壳内时降级」。

**Blocked by:** 01

**Status:** ready-for-agent

- [x] 网页调用桥返回 Promise，可 `await`
- [x] `open_external_link` 在 Safari 打开给定 URL
- [x] 未知 `action` 以错误 reject
- [x] 示例页面在普通浏览器中能降级（无 `window.webkit` 不抛错）
- [x] `ShellCore.handle` 有单测：分发到正确能力、未知 action 报错

## Comments

- 2026-12-09：桥骨架与 `open_external_link` 已实现。
  - `ios/ShellCore/Sources/ShellCore/Bridge.swift`：`ShellCore.handle(action:payload:)` / `handle(messageBody:)` 按 `action` 分发；`open_external_link` 只接受绝对 http(s) URL，经注入的 `ExternalLinkOpening` 打开；未知 action、非法 payload、非法消息体分别以 `BridgeError` reject。
  - `ios/App/ShellWebView.swift`：用 `WKScriptMessageHandlerWithReply` 注册 `native`（`.page` 内容世界），异步分发后成功回 `{ok: true}`、失败回错误文案；`ios/App/SafariExternalLinkOpener.swift` 在主线程调用 `UIApplication.shared.open`（http/https 即 Safari）。
  - 新增 `web/bridge/` 示例页：特性检测 `window.webkit.messageHandlers.native`，壳内 `await` 桥调用，壳外降级为新标签打开、不抛错；目录页已加链接。
  - 新增 7 个 `BridgeTests`（分发、消息体解析、未知 action、缺 URL、非绝对 URL、非 http(s) scheme）；本地 33 个用例全过。App 源文件 `swiftc -parse` 通过（本机无 iOS SDK，无法本地编 WebKit/UIKit）。
  - 文档：`docs/shell-restrictions.md` 新增桥小节并更新记录位置；`docs/sub-app-development.md` 指向桥示例页。
  - 待真机验证：Promise 可 `await`、Safari 打开外链、未知 action reject、普通浏览器降级；CI/部署待推送后确认。
- 2026-12-09（review）：按双轴评审补强：消息边界只接受固定宿主主 frame（`WKFrameInfo.isMainFrame` + `securityOrigin.host`），作为 App-Bound 之外的第二道防线；补 `capabilityUnavailable` 单测（BridgeTests 共 8 个）；修正文档中 `UIApplication.open` 的过时描述，并统一「单向调用也可 `await`」的表述。
- 2026-12-09：真机验证（iPhone 14 / iOS 16.1.1，07 冒烟同一次运行）：桥页面显示「壳内 — 桥可用」，`await` 调用成功；`open_external_link` 拉起 Safari；未知 action 由 `BridgeTests.testUnknownActionRejects` 覆盖，`ShellCore.handle` 另有分发/消息体单测。勾选 1、2、3、5。剩余第 4 项（普通浏览器降级）待用 Safari 或桌面浏览器打开 `https://virgosoy.github.io/pwa-plus/bridge/` 确认顶部显示「普通浏览器 — 不在壳内」且点击不抛错。
- 2026-12-09：补测通过：在普通浏览器打开桥示例页，顶部显示「普通浏览器 — 不在壳内，桥不可用（将演示降级）」，点击按钮走降级路径、不抛错。勾选第 4 项，本工单 5 项全部完成。
