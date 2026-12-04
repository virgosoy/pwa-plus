# pwa-plus 技术事实核查（primary-source 研究）

> 研究日期：2026-12-03。本文只收录能追溯到一手来源（官方文档 / 第一方站点 / 源码 / 规范）的事实，并逐条给出来源 URL。
> 凡无法追溯到一手来源的，标注为「社区共识/未证实」。
> 一手来源优先于二手博客；二手博客只作为指向一手来源的线索。

---

## 1. TrollStore 2（opa334/TrollStore）

- **支持的 iOS 版本范围（官方 README 原文）**：`Supported versions: 14.0 beta 2 - 16.6.1, 16.7 RC (20H18), 17.0`。
  来源：https://raw.githubusercontent.com/opa334/TrollStore/main/README.md

- **iOS 16.1.1 是否支持**：支持。16.1.1 落在 `14.0 beta 2 – 16.6.1` 区间内。
  来源：同上（区间判断）。

- **明确排除的版本**：`16.7.x（除 16.7 RC）与 17.0.1+ 将永远不会被支持`（README 原文），理由是第三个 CoreTrust 漏洞「unlikely」。
  来源：https://raw.githubusercontent.com/opa334/TrollStore/main/README.md

- **iOS 16.x 的安装路径，且 arm64（A11 及更早）与 arm64e（A12 及之后）不同**（ios.cfw.guide 的安装矩阵，覆盖 16.0 beta 6 – 16.6.1 一行）：
  - arm64（A9–A11）：`TrollInstallerX`
  - arm64e（A12–A17 / M1–M2）：`TrollHelperOTA`
  - arm64（A8）：Not Applicable（无方法）
  来源：https://ios.cfw.guide/installing-trollstore/
  （README 本身不写具体安装方法，只说「refer to the guides at ios.cfw.guide」：https://github.com/opa334/TrollStore）

- **「永久签名」的真实含义（来自 README + 机制解释）**：
  - 原理：利用 AMFI/CoreTrust 漏洞——`iOS does not correctly verify code signatures of binaries in which there are multiple signers`，于是 TrollStore 用「伪造的根证书」重签 IPA，iOS 仍接受为合法签名。
  - 因此：**无 7 天 provisioning profile 过期、无需重签、Apple 无法吊销**（签名的信任链不指向 Apple 可吊销的真实证书）。
  - 是否能重启存活：能，但有重要前提。官方 README 明确指出，iOS 重载 icon cache 后，已安装 app 可能「revert back to "User" state and will no longer launch」，需要通过 **persistence helper**（注入到某个系统 app）把 TrollStore 及其安装的 app 重新注册为 "System" 才能再次启动。也就是说，「永久」指不随时间过期、不可吊销；但存在 icon cache 重载后需用 persistence helper 重新注册的已知行为，并非绝对「重启后永远无感」。
  来源（README 原文）：https://raw.githubusercontent.com/opa334/TrollStore/main/README.md
  （CoreTrust/AMFI 机制细节为社区共识层面的解释，README 仅给出「AMFI/CoreTrust bug / multiple signers」这句，未展开伪造根证书/吊销逻辑；后者标注为社区共识。）

- **2026 年末的状态/是否仍有后继工具**：
  - 支持范围未变，`17.0.1+` 仍不支持，README 仍写着需要第三个 CoreTrust 漏洞才可能扩展。
  - 最近的 release 为 **2.1.1（2026-04-01）**，属两年来首次更新但内容仅是一个 entitlement 名称 typo 的修复，未扩大支持范围、无新漏洞。
  - **没有面向 17.0.1+ 的 TrollStore 继任工具**；opa334 精力转向 Dopamine 越狱（Dopamine 支持某些新版本 ≠ TrollStore 支持这些版本，常被混淆）。
  - 社区存在大量「TrollStore 支持 iOS 18/26/27」的假站/骗局，官方 README 是唯一权威来源。
  来源：https://raw.githubusercontent.com/opa334/TrollStore/main/README.md ；release 页 https://github.com/opa334/TrollStore/releases
  （「2.1.1 仅 typo 修复」「无第三个 CoreTrust 漏洞出现（截至 2026-10）」「无继任工具」这些时间性判断来自 GitHub release notes 与社区追踪，非 README 明写，标注为社区共识/未进一步证实。）

---

## 2. Apple 免费开发者账户（Personal Team）限制

Apple 官方页面（`Enable a personal team in Xcode` 一节）给出的确切数字如下：

- **可注册的 App ID 数量**：`You can register up to 10 App IDs, which expire after 7 days.`（最多 10 个 App ID，7 天后过期）
- **可注册的设备数量**：`You can register up to 3 devices, which expire after 7 days.`（最多 3 台设备，7 天后过期）
- **每台设备可同时安装的 app 数量**：`You can install up to 3 apps per device.`（每台设备最多 3 个 app）
- **签名/描述文件有效期**：`Provisioning profiles ... will expire 7 days from issuance. You'll need to rebuild and reinstall your app to your device after expiration.`（7 天到期后需重建并重装）
  来源（一手）：https://developer.apple.com/help/account/basics/about-your-developer-account/

- **「每 7 天多少 app ID」的澄清**：Apple 官方页面**没有**单独列出「每 7 天可创建 X 个 App ID」这类滚动配额；唯一的 7 天约束就是上面的「10 个 App ID 7 天后过期」。社区常说的「免费账户每周约 10 个 App ID」其实就是对这个 10 个上限 + 7 天过期的转述，**不是 Apple 明文发布的另一个独立数字**。标注：Apple 未发布「每周 app ID 配额」独立数字，社区共识数 = 10（即 10-App-ID 上限本身）。

- **设备数量**：3 台（见上）。社区流传的「免费账户 10 台设备」是把付费计划的 100 台设备（或旧口径）与免费档混淆的结果；以 Apple 官方 3 台为准。标注：社区共识存在「10 台」的错误说法，官方为 3 台。

- **Apple 未发布/含糊的部分**：Apple 没有公布「Personal Team 免费账户」在 capabilities（推送、iCloud、HealthKit 等）上的完整支持矩阵；也没有单独公布「每 7 天新建 App ID 次数」或「每 7 天重签次数」。这些如需精确数字，只能以 Xcode 实测为准。

---

## 3. AltStore vs SideStore vs Sideloadly

- **AltStore（Classic）是否仍需要电脑跑 AltServer 做 7 天后台重签**：**是**。官方 FAQ 明确 AltServer 是「companion application for your computer that allows AltStore to sideload apps onto your device」，AltStore 要执行操作必须「on the same WiFi network as a computer running AltServer」或 USB 直连；并建议「launching AltServer at computer startup and leaving it running in the background」以便「automatically refresh your apps throughout the week」。免费 Apple ID 导致的 7 天到期由 AltServer 后台刷新续期。
  来源：https://faq.altstore.io/altstore-classic/altserver
  （「免费 Apple ID = 7 天、付费 $99/年 = 约 365 天」来自同一 FAQ 体系，见 AltStore 文档；标注为 AltStore 官方文档口径。）

- **AltStore 的「免电脑」例外（需注意是 beta / 社区，非 GA）**：AltStore Classic 2.3b1（Patreon beta）可在设置里填 anisette server URL，让手机直接与 Apple 服务器通信完成签名/刷新，从而无需 AltServer/电脑（需 iOS 17.4+）。此外 **AltStore PAL**（仅欧盟/日本/巴西，iOS 18+）无 7 天到期、无需电脑，但**不能安装任意 IPA**、无 JIT。
  来源：https://altstore.io/ （PAL 地区与定位）；免电脑 anisette 选项为社区/beta 口径，标注为社区共识/未证实，未见 AltStore 官方 GA 文档明文。

- **SideStore 是否可在设备上免电脑刷新**：**是**。SideStore 官方表述为「no computer after the initial install, only a Wi-Fi connection」，即首次安装需要电脑，之后仅需 Wi-Fi 即可在设备上刷新。
  来源：https://sidestore.io/

- **SideStore 是否需要自建 anisette server 或付费服务**：**不需要自建、也不需要付费**。官方文档说明：
  - SideStore 0.4.0+ 支持 **anisette-v3** 服务器，生成「per-device」的 anisette 数据，因此使用内置/公共 v3 服务器是安全的、不会锁 Apple ID。
  - 自建 anisette server 只在旧版本（v1 服务器）场景下才被推荐，作为避免锁号的替代方案。
  - 自建是免费可行的：server 开源、Docker 化，官方文档称可在 Render 免费档部署（需信用卡做身份验证，但免费）。
  - 「No account info is sent to the server ever」——签名直接与 Apple 通信，服务器只提供 anisette 数据。
  来源：https://docs.sidestore.io/docs/advanced/anisette

- **Sideloadly（一句话）**：电脑端（macOS/Windows）免费 IPA 侧载工具，无需越狱，支持免费 Apple ID；免费账户下 app 有效期为 7 天，并会在到期前自动重签。
  来源：https://sideloadly.io/

- **一句话对比结论**：需要电脑持续在线重签 → AltStore（Classic）/ Sideloadly；想装好后完全脱离电脑、只在设备上刷新 → SideStore（依赖 anisette server，0.4.0+ 用公共 v3 服务器即可，免费）。三者都受免费 Apple ID 的 7 天 + 3 app 限制约束；要摆脱 7 天限制只有 TrollStore（见第 1 节）。

---

## 4. Capacitor vs 手写 WKWebView shell（核心）

### 4.1 Capacitor 的模型：一个 app 能不能装多个远程 web app？

- **默认模型是「一个 native 工程 = 一个 web app」**。Capacitor 配置里只有一个 `webDir`（打包的 web 资源目录，`should contain the final index.html of your app`）和一个 `server.url`，一个 `appId`。官方文档没有任何「一个 native app 承载多个远程 web app 并分别注入桥」的一手支持说明。
  来源：https://capacitorjs.com/docs/config

- **加载远程内容的一手支持方式只有 `server.url`**：文档定义为 `Load an external URL in the Web View`，但紧接着标注 `This is intended for use with live-reload servers` 与 **`This is not intended for use in production.`**（同样标注也出现在 `allowNavigation` 上）。`server.url` 是 app 级别的单个静态值，不是运行时多 URL 切换机制。
  来源：https://capacitorjs.com/docs/config

- **`server.allowNavigation`**：`Set additional URLs the Web View can navigate to`；默认 `[]`，且默认行为是「所有外部 URL 都在外部浏览器打开，不在 WebView 里」。它用于「允许 WebView 内导航到额外域名」，不是「为多个独立子应用注入桥」的一手机制。
  来源：https://capacitorjs.com/docs/config

- **「单个 app 加载多个远程 web app」目前只能靠社区模式**（非官方支持）：原生代码在 WebView 启动前覆盖 `server.url`（iOS 覆写 `instanceDescriptor()`，Android 用自定义 `CapConfig`），或用 `@capacitor/inappbrowser` / `@capacitor/browser` 打开额外页面，或第三方 `capacitor-dev-server` 运行时切 server.url。这些都标注为社区共识/未证实（无官方一手文档背书）。
  来源（指向官方插件页）：https://capacitorjs.com/docs/apis/inappbrowser ；https://capacitorjs.com/docs/apis （Browser）

- **桥注入的平台差异（对「往每个子应用注入桥」很关键）**：iOS 会把桥作为 `WKUserScript` 注入**每一个** main-frame 文档，所以 `allowNavigation`/远程 `server.url` 页面也能用插件；Android 只在 **app 本体 origin**（`server.url` 或 `https://localhost`）注入桥，导航到 `allowNavigation` 里的其它 host 时插件不可用（报 `<Plugin> is not implemented on android` 或 `Capacitor.getPlatform()` 返回 `web`）。这是一手 bug 报告里确认的行为。
  来源：https://github.com/ionic-team/capacitor/issues/4164 ；https://github.com/ionic-team/capacitor/issues/7454
  （结论性行为描述是官方 GitHub issue 的 root cause 讨论，标注为官方 issue 口径。）

### 4.2 手写 shell：WKWebView 的 Service Worker / 离线能力

- **WKWebView 默认不支持 Service Worker**。Apple Developer Forums 上的明确回复：`Service Workers are not available for WKWebView, except if your app has web browser entitlement`，并建议改用普通 Worker + IndexedDB/LocalStorage/Cookies，或通过 **App-Bound Domains** 让特定域名启用 Service Worker。
  来源：https://developer.apple.com/forums/thread/745615 ；指向的 https://developer.apple.com/forums/thread/722160

- **启用 Service Worker 的唯一公开途径是 App-Bound Domains**：在 Info.plist 声明 `WKAppBoundDomains`（最多 **10 个**域名），并设置 `webViewConfiguration.limitsNavigationsToAppBoundDomains = YES`。二者结合才会在 app-bound 域名上启用 Service Worker 等能力。代价是：WebView 默认进入受限模式（默认拒绝 JS 注入、自定义样式表、cookie 操作、message handler），只有对 app-bound/local 资源才放行这些 API。
  来源：https://webkit.org/blog/10882/app-bound-domains/ （WebKit 官方博客，10 个域名上限）
  （「`WKAppBoundDomains` 声明后默认拒绝这些 API、需 `limitsNavigationsToAppBoundDomains` 放行」是 WebKit 博客原文；「10 域名、无通配、无法运行时扩展」中的后两点为社区共识补充，标注为社区共识。）

- **已知坑**：10 个域名静态上限、不能通配、不能运行时扩展；对「用户可配置任意 server URL」的 shell 场景不友好。这是社区共识（WebKit bugzilla #284348、Tauri/wry issue #1587 等）。
  来源（指针）：https://wiki.webkit.org/show_bug.cgi?id=284348

- **`WKURLSchemeHandler` 是否可用于离线/本地内容**：**是，这是更可靠的离线方案**。它是「A protocol for loading resources with URL schemes that WebKit doesn't handle」，iOS 11.0+ 可用；自定义 scheme 可把「仅存在于用户设备上的内容」（如照片）接入 web 内容；通过 `webView(_:start:)` 开始加载、`webView(_:stop:)` 停止，并需 `WKWebViewConfiguration.setURLSchemeHandler(_:forURLScheme:)` 注册。
  来源（Apple 官方文档原文）：https://developer.apple.com/documentation/webkit/wkurlschemehandler

- **关键限制**：`WKURLSchemeHandler` 只能处理**自定义 scheme**，不能拦截 http/https（WebKit 不允许为 http/https 注册 scheme handler）。因此常见做法是用自定义 scheme（如 `app://`/`sswkurl://`）从本地 bundle/磁盘目录提供离线资源。这一点是 Apple 文档体系内的既有限制 + 社区共识（`Set-Cookie` 不自动处理、请求 body 丢失等坑为社区共识，标注未证实）。
  来源：https://developer.apple.com/documentation/webkit/wkurlschemehandler

### 4.3 Capacitor 开箱即用的原生能力 vs 手写 WKScriptMessageHandler

- **Capacitor 官方插件列表（38 个）**：Clipboard、Share、Filesystem、Local Notifications、Push Notifications、Camera、Haptics、Keyboard、Network、Status Bar、Screen Orientation、Geolocation、Dialog、Action Sheet、Toast、Browser、InAppBrowser、App、Device、Preferences、Splash Screen、Barcode Scanner、Contacts、Calendar、Cookies、File Transfer、File Viewer、Google Maps、Http、Motion、System Bars、Text Zoom、Screen Reader、Privacy Screen、App Launcher、Background Runner、Health Fitness、Local LLM（实验）。
  来源：https://capacitorjs.com/docs/apis

- **注意**：官方 38 个插件里**没有 Biometric/Face ID 插件**（生物识别需用社区插件，如 `@aparajita/capacitor-biometric-auth` 等；社区插件，标注未证实）。Local Notifications（本地通知）有官方插件，Push Notifications 有官方插件。
  来源：https://capacitorjs.com/docs/apis

- **手写 shell 对应的机制是 `WKScriptMessageHandler`**：`An interface for receiving messages from JavaScript code running in a webpage`。JS 侧调用 `window.webkit.messageHandlers.<name>.postMessage(<body>)`，原生侧实现 `userContentController(_:didReceive:)` 接收；如需回传值用 `WKScriptMessageHandlerWithReply`。
  来源（Apple 官方文档原文）：https://developer.apple.com/documentation/webkit/wkscriptmessagehandler

- **结论性对比**：剪贴板、分享、文件、通知（本地/推送）、震动、相机、地理位置等 Capacitor 官方即开箱可用，无需自写 Swift 桥；生物识别官方不提供、需社区插件。手写 WKWebView 则需要逐一对每个能力写 `WKScriptMessageHandler` + 对应原生实现，工作量随能力数量线性上升。如果目标是「一个 shell 注入多个远程子应用」，Capacitor 的「单 webDir + 单 server.url + Android 只对 app origin 注入桥」模型并不天然契合，反而手写 WKWebView + 自定义 scheme handler 更能控制离线与多来源注入。

---

## 5. GitHub Pages 离线 / Service Worker 行为 vs 免费替代

### 5.1 GitHub Pages 的路径与 scope

- **仓库站点（project site）默认在子路径下**：`http(s)://<owner>.github.io/<repositoryname>`，且「Maximum of one pages site per repository」。
  来源：https://docs.github.com/en/pages/getting-started-with-github-pages/about-github-pages

- **由此带来的 Service Worker scope 限制**：SW 默认 scope = 其脚本所在目录的路径（规范行为）。仓库站点下 SW 脚本位于 `/repo/sw.js`，scope 被限制在 `/repo/`，无法控制站点根域。用**自定义域名**则站点从该域名的 apex/根路径提供服务，scope 变为根，才能覆盖全站。
  来源（scope 规则，作为指针）：https://www.w3.org/TR/service-workers/ ；https://developer.mozilla.org/docs/Web/API/ServiceWorkerContainer/register
  （scope 默认值规则属 W3C Service Worker 规范，MDN 仅作可读性指针。）

- **自定义域名支持**：GitHub Pages 支持「host your site on GitHub's github.io domain or your own custom domain」；为 apex 需配 `ALIAS/ANAME/A` 记录，为子域需 `CNAME` 指向 `<user>.github.io`（不含仓库名）。
  来源：https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site ；https://docs.github.com/en/pages/getting-started-with-github-pages/about-github-pages

### 5.2 GitHub Pages 能否设置自定义 HTTP header（cache-control 等）

- **不能**。GitHub Pages 没有 `_headers` 文件机制，无法配置自定义响应头。GitHub Support 在官方社区讨论中的原话：`We set the following Cache-Control header for all GitHub Pages content: Cache-Control: max-age=600 ... we don't currently provide a way to alter the value.`（默认对全部内容返回 `Cache-Control: max-age=600`，即 10 分钟，且不可修改；自动生成 `ETag`/`Last-Modified`）。
  来源：https://github.com/orgs/community/discussions/11884
  （注意：这条是 GitHub Support 在社区讨论中的确认，**不是 docs.github.com 上的正式文档页**——Apple/GitHub 官方没有专门写「你不能设 header」的文档，此处以 GitHub Support 的公开答复为准。）

### 5.3 免费替代对比（Cloudflare Pages / Netlify / Vercel）

三者在「根 scope + 自定义 header + 自定义域名」上都优于 GitHub Pages（都能让 SW scope 到根，都能配 header）：

- **Cloudflare Pages**：
  - 自定义 header：通过 `_headers` 文件（纯文本、放输出目录），`Headers defined in the _headers file override what Cloudflare ordinarily sends`；最多 100 条 header 规则，每行 2000 字符上限；支持 `!` 移除 header；不影响 Pages Functions 动态响应。
    来源：https://developers.cloudflare.com/pages/configuration/headers/
  - 自定义域名：支持，且免费档每项目最多 **100 个**自定义域名；免费档 500 builds/月、1 个并发 build。
    来源：https://developers.cloudflare.com/pages/platform/limits/

- **Netlify**：
  - 自定义 header：`_headers` 文件（放 publish 目录），支持 `/*` 根路径通配；「headers are global for all builds」。自定义 header 只作用于 Netlify 自己 serving 的静态文件，不作用于函数/SSR。
    来源：https://docs.netlify.com/routing/headers/
  - 自定义域名：支持；且 Netlify 注明自定义域名才能跨子域写 cookie（`netlify.app` 在 Public Suffix List 中）。
    来源：https://docs.netlify.com/routing/headers/

- **Vercel**：
  - 自定义 header：在 `vercel.json` 中配置自定义 header（官方文档指向 Project Configuration → headers）。
    来源：https://vercel.com/docs/edge-network/headers
  - 自定义域名：支持（Hobby 免费档）；Hobby 档有带宽/build/deployment 等配额。
    来源：https://vercel.com/docs/limits/overview

- **结论**：需要「根 scope + 自定义 cache-control/header + 自定义域名」的离线 PWA，GitHub Pages 是四项里最受限的（子路径 scope + 不可改 header），Cloudflare Pages / Netlify / Vercel 免费档均可满足（根 scope、`_headers`/`vercel.json`、自定义域名）。

---

## 关键未决事实 / 需要进一步确认

以下条目无法在一手来源中完全坐实，需进一步核实或实测：

1. **TrollStore 的「伪造根证书 / 不可吊销 / 绝对重启存活」细节**：README 只给出「AMFI/CoreTrust bug / multiple signers」与「icon cache 重载后需 persistence helper 重新注册为 System」；「Apple 无法吊销伪造根证书」「重启后永不过期」的完整机制解释属社区共识，未找到 opa334 逐字说明。
2. **TrollStore 2026 年末的时间性状态**：`2.1.1（2026-04-01）仅 typo 修复`、`截至 2026-10 无第三个 CoreTrust 漏洞`、`无面向 17.0.1+ 的继任工具` 这些来自 GitHub release notes 与社区追踪，README 未逐字明写（README 只写「16.7.x 与 17.0.1+ will NEVER be supported / unlikely」）。
3. **Apple 免费账户的「每 7 天 app ID 次数」**：Apple 官方只写「10 个 App ID，7 天过期」与「3 台设备、3 个 app/设备」；社区常说的「每周约 10 个 App ID」是同一数字的转述，非 Apple 发布的独立配额。Apple 也未公布免费账户的完整 capability 支持矩阵。
4. **AltStore 的「免电脑 anisette 刷新」**：仅见于 beta（Patreon 2.3b1）与社区报道，未见 AltStore 官方 GA 文档明文；「iOS 17.4+」等门槛属社区口径，标注未证实。
5. **Capacitor「加载多个远程 web app」**：官方文档只有单 `server.url`（且标注 not for production）与 `allowNavigation`；所有「单 app 多远程来源」方案（原生覆写 server.url、capacitor-dev-server 等）均为社区模式，无官方一手背书。Android「只对 app origin 注入桥」的一手来源是 GitHub issue #4164 / #7454 的 root cause 讨论，非正式文档。
6. **WKWebView 的 Service Worker 细节**：Apple 官方没有一篇「WKWebView Service Worker 支持矩阵」文档；「默认不支持、需 web browser entitlement 或 App-Bound Domains（10 域名上限）」来自 Apple Developer Forums 回复与 WebKit 官方博客，非官方 API reference 条文。WKWebView 的 HTTP 缓存是否持久、是否会被系统驱逐的具体规则，Apple 未在公开文档中给出精确承诺（社区普遍描述为不可靠/会话级，标注未证实）。
7. **GitHub Pages 的默认 header**：`Cache-Control: max-age=600` 来自 GitHub Support 在社区讨论中的答复，**不是 docs.github.com 正式文档**；GitHub 官方没有发布「Pages 默认响应头清单」或「不支持自定义 header」的正式说明页。
8. **Vercel/Cloudflare/Netlify 免费档的具体配额数字**（带宽、build 次数等）：本文只引用了各官方 limits 页面的部分字段（如 CF Pages 500 builds/月、100 自定义域名），其余配额未逐项展开，决策前应以各官方 limits 页当前数值为准。
