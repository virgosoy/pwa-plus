# 子应用（网页）开发交接说明 — pwa-plus

> **这是一份自包含的交接文档。** 把整份文件交给负责开发网页子应用的 agent 即可，无需其他上下文。
> 适用设备（宿主）：iPhone 14 / iOS 16.1.1，个人自用。
> 日期：2026-12-07。

---

## 1. 背景

- 宿主是一个**自签名的 iOS 壳**（原生 `WKWebView`），它加载并展示一个个「子应用」。
- **子应用 = 托管在 GitHub Pages 上的普通网页**，被壳加载后可通过注入的 JS 桥调用原生能力。
- 目标：用一个壳装多个网页子应用，突破 Safari PWA 的限制。

## 2. 关键事实（务必先读，别搞错）

1. **不需要 PWA**：不需要 `manifest.json`、不需要「可安装」。子应用就是普通 HTML/JS 网页。
2. 子应用必须托管在**同一个注册域** `virgosoy.github.io` 下（App-Bound Domains 清单只含它）。
3. 当前路径约定：`https://virgosoy.github.io/pwa-plus/<subpath>/`（每个子应用一个子路径目录）。
4. **不能指向任意第三方 URL**：壳里访问清单外的域会被拦截（已验证）。子应用引用的资源也应来自同域或可信来源。
5. 已真机验证（E1–E4 全通过）：App-Bound Domains 下 **Service Worker 离线 + JS 桥可共存**、**一个域覆盖多个子路径**、**外域被拦**。

## 3. 桥 API（网页侧）

壳已注册一个名为 `native` 的消息处理器。网页发送消息：

```js
window.webkit.messageHandlers.native.postMessage(body);
```

- `body` 是任意可 JSON 序列化的对象。
- **必须做特性检测**：不在壳里（如电脑浏览器）时 `window.webkit` 为 `undefined`。

推荐写法：

```js
const native = window.webkit?.messageHandlers?.native;

function callNative(action, payload) {
  if (!native) return null; // 不在壳里，降级
  native.postMessage({ action, payload });
  return true;
}

// 示例
callNative("share", { url: location.href });
```

**消息约定（建议）**：`{ action: string, payload?: any, id?: string }`。
**返回值**：目前是单向 `postMessage`；若需要原生回传结果，壳侧要改用 `WKScriptMessageHandlerWithReply`（需壳配合，第二批再做）。

**可用 action 清单：待定**（见 §8），第一批要与壳一起定。

## 4. 离线（可选，按需添加）

- 需要离线才加 Service Worker；不需要就完全不用加。
- SW 只能控制它所在目录：放在 `/pwa-plus/<subpath>/sw.js`，scope 就是该子路径，不会影响其他子应用。
- 注册相对路径，缓存自身：

```js
navigator.serviceWorker.register('./sw.js');
```

- GitHub Pages 的缓存头固定为 `Cache-Control: max-age=600`，**不能自定义**；离线靠 SW，不靠 HTTP 缓存。
- 注意：iOS 16.x 的 WKWebView 可能驱逐 SW 缓存；重要数据另存（IndexedDB / 原生侧）。

## 5. 托管与部署

- 仓库：`virgosoy/pwa-plus`，通过 GitHub Actions 部署到 GitHub Pages（`deploy-pages.yml`）。
- 站点根：`https://virgosoy.github.io/pwa-plus/`；子应用放各自子路径（如 `a/`、`b/`）。
- 新增子应用 = 新增一个子路径目录；**同域下新增子路径不需要改 App-Bound 清单、不需要重新签名壳**。

## 6. 开发与调试

- **电脑浏览器可直接开发**：UI/逻辑都能跑，只是桥不可用（用上面的特性检测降级）。
- **桥和离线必须在壳里真机测**：WKWebView 行为不等同于桌面浏览器。
- 建议每个子应用放一个「桥状态」小提示（是否检测到 `native`），方便确认是否在壳内。

## 7. 安全

- 只用 HTTPS。
- **不要加载第三方不可信脚本**：网页里的脚本能调用桥，等于能触发原生能力。
- 壳侧应对 `action` 做**白名单校验**，别让网页随意调用危险原生 API（文件、剪贴板、分享等要有边界）。

## 8. 待定 / 需与壳一起决定

- 第一批原生能力清单（剪贴板 / 分享 / 文件 / 通知 / 相机 / 生物识别…）。
- 消息协议是否加 `id` + 回调，是否改用 reply handler 实现同步返回。
- 是否抽一个共享 JS SDK（把 `postMessage` 封装成 `native.share()` / `native.clipboard.write()` 等）。

> 在这些定下来之前，网页侧按 §3 的 `{action, payload}` 约定写即可，壳侧再对接。

## 9. 当前实现约束（来自 ADR-0001 / 现状）

- 固定域名清单，**暂不支持任意 URL**。
- App-Bound Domains 上限 10 个注册域、不能通配、编译时写死；当前只用了 `virgosoy.github.io` 一个。
- 原型壳目前**硬编码各子应用 URL**；未来的正式壳若做「子应用菜单/可配置」，由壳侧负责，不在本文档范围。

## 10. 参考文件

- 测试页样例（桥 + SW）：`prototype/app-bound-domains-sw/web/index.html`、`web/sw.js`
- 一手来源研究：`docs/research/pwa-plus-technical-facts.md`
- 架构决策：`docs/adr/0001-fixed-host-list-no-arbitrary-url.md`
- 故障回退：`docs/setup/troubleshooting.md`
- 开发侧回退与约束：`draft.md`
