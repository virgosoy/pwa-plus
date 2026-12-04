# ADR-0001：子应用采用固定域名清单，暂不支持任意 URL

## Status

Accepted（2026-12-03）。可被后续 ADR 取代。

## Context

壳基于 WKWebView，默认不支持 Service Worker。要在壳内做离线，唯一公开途径是 App-Bound Domains（`WKAppBoundDomains`），其约束是：域名清单编译时写死、最多 10 个注册域、不能通配、不能运行时扩展。

由此产生分叉：

- 固定域名清单 → 可启用 Service Worker 离线，JS 桥（`WKScriptMessageHandler`）对 app-bound 域可用。
- 任意 URL 动态新增子应用 → App-Bound Domains 不可用，离线只能原生实现（`WKURLSchemeHandler` / 预取）。

背景详见 `docs/research/pwa-plus-technical-facts.md` 第 4、5 节。

## Decision

采用**固定域名清单**方案：

- 所有子应用托管在单一 GitHub 用户的 GitHub Pages 上，即一个注册域 `<username>.github.io`；多个子应用是该域下的不同路径，合计占用 1/10 个域名名额。
- **暂不支持任意 URL**（运行时从 URL 动态新增子应用）。该能力记为「延迟」，如未来需要再评估。

## Consequences

- 正向：可在壳内用 Service Worker 做离线；JS 桥对 app-bound 域可用。
- 约束：域名清单编译进 `Info.plist`；新增/变更域名需重新编译、重新签名、重装。
- 待验证：一个注册域是否覆盖其全部子路径/子域，需在 prototype 中实测确认（研究文件已标注）。
- 何时会用到额外名额：某子应用绑自定义域名、或指向第三方 host（当前均不在范围内）。
