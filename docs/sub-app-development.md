# 子应用（网页）开发交接说明 — pwa-plus

> **这是一份交接文档，主要面向不熟悉本仓库的 agent。** 网页侧规则是自包含的；标有「仅本仓库」的引用需要 pwa-plus 仓库的访问权，没有也不影响开发。
> 适用设备（宿主）：iPhone 14 / iOS 16.1.1，个人自用。
> 最后核对：2026-12-18（同步多实例保活、切换器、焦点恢复与切换器截图设置；真机验收脚本见 `docs/setup/app-switcher-qa.md`）。

---

## 1. 背景

- 宿主是一个**自签名的 iOS 壳**（原生 `WKWebView`），它加载并展示一个个「子应用」。
- **子应用 = 托管在 `virgosoy` 账号 GitHub Pages 上的普通网页**，被壳加载后可通过注入的 JS 桥调用原生能力。
- 目标：用一个壳装多个网页子应用，突破 Safari PWA 的限制。

## 2. 关键事实（务必先读，别搞错）

1. **不需要 PWA**：不需要 `manifest.json`、不需要「可安装」。子应用就是普通 HTML/JS 网页。
2. 子应用必须托管在**同一个注册域** `virgosoy.github.io` 下（App-Bound Domains 清单只含它），并且必须发布在 **`virgosoy` 账号的 GitHub Pages** 上；**不要配自定义域名**——换 host 就要改壳、重签、重装。
3. **路径任意**：`https://virgosoy.github.io/<任意路径>/` 都可以，例如 `/pwa-plus/a/`、`/notes/`，也可以来自不同仓库。`/pwa-plus/<subpath>/` 只是本仓库 `web/` 的发布约定，**不是平台要求**。
4. **页面导航不能去外域**：壳里导航到清单外的域会被拦截（已验证）。但通过桥的 `http_request` 可以请求任意 URL 的**数据**（原生代理，不受 CORS 限制）——这是两回事：导航受限，取数据不受限。
5. 已真机验证（E1–E4 全通过）：App-Bound Domains 下 **Service Worker 离线 + JS 桥可共存**、**一个域覆盖多个子路径**、**外域被拦**。
6. **网站数据可能被整体清理**：壳提供「存储与清理」，**可能**删除所有子应用共享的 cookie、localStorage、IndexedDB、离线数据和 HTTP 缓存；清理不按子应用拆分。不要假设数据永久保留；登录态可能被清，子应用要能重新登录。
7. **多实例与保活**：同一个子应用可以同时在多个**实例**里运行（同一入口相对路径默认单例，但可以从地址栏的「选择运行中的实例」面板「新建实例」或长按最近访问强制新建多实例）。每个运行中实例有独立 WebView：DOM、JS 内存、输入内容与滚动位置互相独立；但所有实例仍共享同一份**网站数据**（cookie / localStorage / IndexedDB），`sessionStorage` 按 WebView 隔离。壳默认保活 4 个运行中实例（设置范围 1~6）；超出时最久未使用的非当前实例会被**回收**（WebView 销毁，页面内存状态丢失，切换器卡片保留为「已回收」，点按后重新加载）；壳重启后最近使用的卡片自动重新加载为运行中实例，其余未关闭卡片恢复为「未打开」占位，点按重新加载（不恢复页面内存状态）。**子应用必须把需要保留的数据写入 localStorage / IndexedDB / 远端，不要依赖页面内存状态永久保留；页面应能承受随时重新加载，并处理同一份共享存储被多个实例同时写入（后写覆盖）。**
8. **切换与设置对页面的影响**：切走或打开切换器时，壳会让当前页面失焦、收起键盘，并记录滚动位置与焦点元素；切回时恢复滚动，若设置「切回时恢复输入焦点」开启（默认开）则重新聚焦离开前的元素并弹出键盘，关闭时只恢复文本与滚动、不自动弹键盘。卡片名称显示页面标题（只在页面加载完成 `didFinish` 时读取 `document.title`；无标题时显示入口相对路径；加载后动态改标题不会立即更新卡片，下次加载完成才反映）。壳会在切换/打开切换器/打开地址栏选择面板/回收时采集切换器截图作为预览（默认只在壳内存；开启「重启后保留切换器截图」后写入壳沙盒，重启后未打开卡片显示变灰的上次截图，可在设置里清除）。页面无需处理这些机制，也不要依赖壳的内部标记/状态。

## 3. 桥 API（网页侧）

壳注册一个名为 `native` 的消息处理器，采用**请求/响应**模型：调用返回 Promise。

```js
const native = window.webkit?.messageHandlers?.native;

// 不在壳里（电脑浏览器）时 native 为 undefined，要降级
function callNative(action, payload) {
  if (!native) return Promise.reject(new Error("不在壳内"));
  return native.postMessage({ action, payload });   // 返回 Promise
}
```

- **必须做特性检测**：不在壳里时 `window.webkit` 为 `undefined`。
- 消息体：`{ action: string, payload?: any }`。
- 所有调用都可 `await`（统一走 `WithReply`）；单向调用（如打开外部链接）通常忽略返回值。

### 3.1 `open_external_link`（单向）

网页不能把外链交给 Safari（页面导航受 App-Bound 限制），所以走桥：

```js
callNative("open_external_link", { url: "https://example.com" });
```

单向调用通常忽略返回值；因为统一用 `WithReply`，也可以 `await` 到 `{ ok: true }`。

### 3.2 `http_request`（请求/响应，绕过跨域）

原生用 URLSession 发请求，**不受浏览器 CORS 限制**。

```js
const res = await callNative("http_request", {
  method: "POST",
  url: "https://api.example.com/data",
  headers: { "Content-Type": "application/json", Authorization: "Bearer xxx" },
  body: JSON.stringify({ a: 1 }),   // 文本
  timeout: 15000
});
// res = { status, headers, body }   // body 为文本
```

约定：
- 支持 GET / POST；`method` 省略时默认 GET。
- `headers` 由网页**任意自定义**——认证就是网页自己放 token/header。
- `body` 为文本；`timeout` 单位为毫秒，省略时默认 30000（30 秒）。
- **桥不转发、不同步 cookie**：不要依赖 web view 的登录态；桥也不使用本地 HTTP 缓存，每次请求都会发到服务器。
- 返回 `status` / `headers` / `body`（文本）。响应 body 按 `Content-Type` 的 `charset` 解码：支持 UTF-8、GB18030、GBK、GB2312、Big5；缺省或未知 charset 按 UTF-8。无法解码（含二进制，图片/文件）会 reject；请求侧不能指定编码。
- **任何 HTTP 响应（含 4xx/5xx）都会 resolve**，调用方需自己检查 `status`；只有网络失败或超时才 reject。
- 实际可用的是 HTTPS（iOS ATS 默认拦截 `http://`；`open_external_link` 交给 Safari 的链接不受此限）。

- 桥示例（公网）：`https://virgosoy.github.io/pwa-plus/bridge/` 演示特性检测、`open_external_link`、`http_request`，以及不在壳内时降级。源码在 `web/bridge/`（仅本仓库）。
- 字符集验收页（公网）：`https://virgosoy.github.io/pwa-plus/charset/` 在壳内验证新浪 GB18030、腾讯 GBK、腾讯 UTF-8 JSON 与二进制拒绝。源码在 `web/charset/`（仅本仓库）。
- MCP 测试页（公网）：`https://virgosoy.github.io/pwa-plus/mcp/` 演示网页侧 MCP 客户端（modern / legacy 双代际、SSE 解析、`x-mcp-header`）。源码在 `web/mcp/`，设计见 `docs/adr/0004-web-side-mcp-client.md`（仅本仓库）。

## 4. 离线（可选，按需添加）

- 需要离线才加 Service Worker；不需要就完全不用加。
- SW 只能控制它所在目录：放在子应用的部署目录下（如 `.../sw.js`），scope 就是那个目录，不会影响其他子应用；与部署在 `/pwa-plus/` 还是其他路径无关。
- 注册相对路径，缓存自身：

```js
navigator.serviceWorker.register('./sw.js');
```

- 现成样例：`https://virgosoy.github.io/pwa-plus/sw/`（源码 `web/sw/`，仅本仓库），显示 SW 注册状态、网络状态与渲染时间，可用来验证壳的「刷新」在离线时仍由 SW 兜底。

- GitHub Pages 的缓存头固定为 `Cache-Control: max-age=600`，**不能自定义**；离线靠 SW，不靠 HTTP 缓存。
- 注意：iOS 16.x 的 WKWebView 可能驱逐 SW 缓存；重要数据另存（IndexedDB / 原生侧）。
- 壳的「清除缓存」会删除离线数据并注销 Service Worker；下次联网加载子应用时会重新注册。不要假设离线缓存永久存在。

## 5. 托管与部署

**唯一硬约束**：HTTPS + host `virgosoy.github.io`，网页必须发布在 `virgosoy` 账号的 GitHub Pages 上。路径本身不受限。

- 本仓库：`virgosoy/pwa-plus`，GitHub Actions（`deploy-pages.yml`）把 `web/` 发布到 `https://virgosoy.github.io/pwa-plus/`。子应用 = `web/` 下的子目录，如 `web/a/` → `/pwa-plus/a/`。
- 其他仓库：在 `virgosoy` 账号下新建仓库 `foo` 并发布其静态文件，即得到 `https://virgosoy.github.io/foo/`；仓库名为 `virgosoy.github.io` 时发布到站点根。仓库名决定一级路径。
- 最小步骤：新建/复用仓库 → 放静态文件 → Settings → Pages 选择发布源（Actions 或分支目录）→ 等部署完成 → 用得到的 `https://virgosoy.github.io/...` 路径在壳里打开。
- 新增子应用（新路径或新仓库）**不需要改 App-Bound 清单、不需要重新签名壳**；同一注册域下的路径可在运行时变化。
- **不要配置自定义域名**：域名会变成别的主机，不在 App-Bound 清单里，壳无法加载（除非改壳重签）。

## 6. 开发与调试

- **电脑浏览器可直接开发**：UI/逻辑都能跑，只是桥不可用（用上面的特性检测降级）。
- **桥和离线必须在壳里真机测**：WKWebView 行为不等同于桌面浏览器。
- 建议每个子应用放一个「桥状态」小提示（是否检测到 `native`），方便确认是否在壳内。

## 7. 安全

- 只用 HTTPS。
- **不要加载第三方不可信脚本**：网页里的脚本能调用桥，等于能触发原生能力。
- 壳侧应对 `action` 做**白名单校验**，别让网页随意调用危险原生 API（文件、剪贴板、分享等要有边界）。

## 8. 已定的桥约定（v1）

- 仅两项能力：`open_external_link`（单向）、`http_request`（请求/响应）。
- 剪贴板、系统分享**不走桥**，用网页自带 API。
- 协议：`WKScriptMessageHandlerWithReply`，调用返回 Promise。
- 详见 `docs/adr/0002-bridge-capabilities-and-protocol.md`（仅本仓库）。
- 后续可能加（**尚未实现，不要依赖**）：manifest（`apps.json`）驱动的子应用清单、二进制请求、更多原生能力。

> 当前壳已实现 `open_external_link` 与 `http_request`；网页侧按 §3 的 `{action, payload}` 约定写即可。`http_request` 的 `timeout` 单位为毫秒，省略时默认 30 秒。

## 9. 当前实现约束（来自 ADR-0001 / 现状）

- 固定域名清单，**暂不支持任意宿主 URL**；同一宿主下任意子路径都可以。
- 壳提供整体网站数据清理；子应用不能通过桥触发清理，也没有按子应用的存储隔离；多实例之间也共享同一份网站数据。
- **页内导航不新开实例**：子应用内指向同一固定宿主的链接在当前实例的 WebView 内导航（更新该实例的最近路径、标题、地址栏与最近访问），不会新建或切换实例；只有用户显式动作（地址栏提交、点按/长按最近访问、切换器）才会创建或切换实例。占位卡片重新加载时会加载该实例的最近路径（若仍在固定宿主），不一定回到入口路径，入口页应能处理。
- **实例可能被回收或重启后变占位**：任何非当前实例都可能因保留实例个数上限被回收；壳重启后最近使用的卡片会自动重新加载（页面从头开始），其余未关闭卡片都变为「未打开」占位——重新加载后页面从头开始；不要把未保存的表单内容或页面内计算状态当作持久数据。
- 焦点恢复依赖标准可聚焦元素（`input` / `textarea` / `select` / `contenteditable` 等）在切走与切回之间保持存在；页面重绘或替换 DOM 会导致找不到原来的元素、无法恢复焦点。壳用临时属性 `data-pwa-plus-focus-marker` 与 `window.__pwaPlusPageState` 记录状态，属于壳内部实现，页面不要依赖或复用这些名字。
- **切换器截图与磁盘占用**：「重启后保留切换器截图」默认关闭；开启后壳把切换器截图（JPEG）保存到壳沙盒用于重启后的占位卡片，属于壳自身数据，不属于网站数据，关闭设置/清除/关闭卡片时删除。子应用无法控制该设置，页面内容会被截成切换器截图，不应假设截图不会落盘。
- App-Bound Domains 上限 10 个注册域、不能通配、编译时写死；当前只用了 `virgosoy.github.io` 一个。
- 完整限制清单（含输入规则、放开方式与记录位置）见 `docs/shell-restrictions.md`（仅本仓库）。
- 壳启动时自动恢复上次最近使用的卡片，没有恢复卡片时停在「最近访问」启动页；子应用通过地址栏输入路径（或从「最近访问」/切换器）打开，**不需要改壳**。未来的正式壳若做「子应用菜单/可配置」，由壳侧负责，不在本文档范围。

## 10. 参考文件

- 桥示例（公网）：`https://virgosoy.github.io/pwa-plus/bridge/`；MCP 示例：`https://virgosoy.github.io/pwa-plus/mcp/`
- SW 离线自检（公网）：`https://virgosoy.github.io/pwa-plus/sw/`；源码 `web/sw/index.html`、`web/sw/sw.js`（仅本仓库）
- 一手来源研究：`docs/research/pwa-plus-technical-facts.md`（仅本仓库）
- 架构决策：`docs/adr/0001-fixed-host-list-no-arbitrary-url.md`、`0002-bridge-capabilities-and-protocol.md`、`0003-offline-via-service-worker.md`、`0004-web-side-mcp-client.md`（仅本仓库）
- 故障回退：`docs/setup/troubleshooting.md`（仅本仓库）
- 开发侧回退与约束：`draft.md`（仅本仓库）
- 多实例与切换器：`docs/adr/0005-multi-instance-webviews-and-switcher.md`、`docs/setup/app-switcher-qa.md`（仅本仓库）
