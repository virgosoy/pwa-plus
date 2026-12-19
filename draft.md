# draft — 开发实现回退与硬约束（pwa-plus）

> 草稿：只记录「写代码 / 实现壳」相关的回退方案与硬约束。
> 装机、Pages 部署类回退见 `docs/setup/troubleshooting.md`；安装流程见 `docs/setup/ios-install-paths.md`。
> 日期：2026-12-07（2026-12-18 更新 §G）。

---

## A. 构建层（CI / XcodeGen）

| 现象 | 根因 | 回退 / 修复 |
|---|---|---|
| `exit code 65` | 缺 `@main` 入口（XcodeGen 不生成 Xcode 模板的 `App.swift`） | 在 `AppShell.swift` 补 `@main struct ...: App`。**已修** |
| 构建报 Info.plist 重复 | `Info.plist` 生成在 `sources` 目录内，被当资源重复打包 | `project.yml` 的 `info.path` 放到 sources 外。**已修** |
| `xcodebuild -scheme` 找不到 scheme | 未声明共享 scheme | `project.yml` 显式声明 `schemes`。**已修** |
| CI 日志难读、反复失败 | — | 本地 Mac 打开 `ios/PwaPlus.xcodeproj` 直接 Run，先定位编译错误 |

## B. 壳实现层（WKWebView）—— 最关键

**当前假设（ADR-0001）**：App-Bound Domains 下，Service Worker 离线 + JS 桥（`WKScriptMessageHandler`）能共存。

| 验证失败 | 回退方案 |
|---|---|
| **E1 FAIL**（SW 离线不成立） | 离线改走**原生 `WKURLSchemeHandler`**：用自定义 scheme（如 `app://`）从本地 bundle/磁盘供资源。注意它**不能拦 http/https** |
| **E2 FAIL**（桥不通） | 重新验证桥的注入点；可能需要调整 `limitsNavigationsToAppBoundDomains` 策略或改用 `WKScriptMessageHandlerWithReply` |
| E1/E2 任一 FAIL | **ADR-0001 重开**，或由新 ADR 取代 |

## C. 影响编码的硬约束（别踩）

- **App-Bound Domains**：最多 **10 个注册域**、**不能通配**、**编译时写死**（加域需重编译+重签）；受限模式下 JS 注入/样式表/cookie 操作只对 app-bound 域放行。
- 当前所有子应用都在 `virgosoy.github.io/pwa-plus/` **一个注册域**下 → 只占 1 个名额。
- **WKURLSchemeHandler** 只能处理自定义 scheme，**不能拦截 http/https**。
- **WKWebView 默认无 Service Worker**；只有 App-Bound Domains（或 web browser entitlement）才开启。
- 签名限制：走 Sideloadly / iLoader 时**7 天 / 3 app**；TrollStore **无此限制**。

## D. 桥的第一批原生能力（待 grill 决策）

- 候选：剪贴板、分享、文件、通知、相机、生物识别。
- 参考：Capacitor 官方有剪贴板/分享/文件/通知/相机，**无生物识别**（需社区插件或自写）。
- 待定：具体清单、消息协议格式（`action` + `payload` + 回调）、错误处理约定。

## E. 下一步

1. 真机跑 `prototype/app-bound-domains-sw/TEST-PLAN.md` 的 E1–E4。
2. 按 **B** 分流：全 PASS → 维持 ADR-0001；任一 FAIL → 走回退并重开 ADR。
3. 进 `/grill-with-docs` 定壳实现（签名、离线策略、桥能力清单）→ `/to-spec` → `/to-tickets` → `/implement`。

## F. grilling 定稿（2026-12-07）

- **签名**：v1 **暂用 iLoader**（免费 Apple ID，7 天）；TrollStore 后续按需再评估。暂定，非 ADR。
- **子应用管理**：v1 = **运行时输入相对路径**（拼到固定宿主 `https://virgosoy.github.io`）；manifest（`apps.json`）驱动=后续。
- **部署位置**：**不限**。单仓库子路径（`/pwa-plus/a`）与多仓库（`/repoA`）可并存，壳只认相对路径、不感知仓库结构。
- **壳 UI**：地址栏 + 返回/刷新 + **最近访问**（本地存）。
- **存储**：子应用**共享**默认存储（cookie/localStorage 共享），不做隔离。
- **桥**：`open_external_link`（单向）+ `http_request`（请求/响应）；剪贴板/分享走 web API。协议用 `WKScriptMessageHandlerWithReply` + Promise。HTTP 任意 URL、GET/POST、文本、timeout、认证走 header、不碰 cookie。见 ADR-0002。
- **离线**：SW-only，子应用自负，非绝对保证（iOS 可能驱逐缓存）。见 ADR-0003。
- **ADR-0001**：已收窄为「宿主固定，路径可运行时输入」。

## G. 后续想法（记录，未排期）

- **输入时仍能切子应用**（2026-12-10；**2026-12-18 已落地**）：输入时隐藏上下固定栏（shell 工单 10）之外，键盘上方新增紧凑入口条「上一个 app」「切换」（app-switcher 工单 06），输入期间也可切换/往返实例。仍待真机验收观察入口条易用性；边缘手势/悬浮按钮暂不做。
- **多实例保活与切换器**（2026-12-18 已实现，待真机验收）：每个显式打开的子应用是独立 WKWebView 的**实例**，按 LRU 默认保活 4 个（1~6）、整屏卡片切换器、同路径 `#序号` 多实例、重启恢复「未打开」占位、三个设置项（切回恢复输入焦点 / 保留实例个数 / 重启保留切换器截图）。规格见 `.scratch/app-switcher/spec.md` 与 `docs/adr/0005-multi-instance-webviews-and-switcher.md`，真机脚本见 `docs/setup/app-switcher-qa.md`。待验收的三项风险与回退方向：
  - 默认 4 个 WKWebView 的内存表现：超标时可调低 `AppSettingsValues.defaults.retainedInstanceCount` 或范围（需同步单测与 ADR-0005）。
  - 隐藏/显示后滚动是否稳定：当前优先依赖 WebView 保活，另有 JS 记录 `scrollX/scrollY` 恢复兜底（`InstancePageStateScript`）；真机若不稳再改 JS 恢复时机或 WebKit 可见性策略。
  - JS 焦点恢复是否稳定：开启设置时用标记元素重新聚焦并 `becomeFirstResponder()`；不稳定时用户可关闭「切回时恢复输入焦点」，再评估改进方案。
- **页面声明名称/图标**（2026-12-18 记录）：app-switcher spec 写「manifest 名称/图标优先，否则 `document.title`，再否则入口路径 + 默认图标」；当前实现只取加载完成时的 `document.title`，无标题时回退入口路径，未解析 manifest、卡片无页面图标。如需要，单开一张工单做。
- **加载进度条的配套「停止」按钮**（2026-12-19 记录，未排期）：加载网页时把底栏「刷新」按钮变为「停止」，点按停止当前实例加载（类似 Safari）。本期只做进度条，此项另行评估。
- **给桥加流式能力**（2026-12-10）：MCP 的 Streamable HTTP 允许服务端用 SSE 持续返回事件，并在最终响应后关闭流。现在 `http_request` 会缓冲整个响应体，等连接关闭或超时；如果服务端保持流打开，网页只能等到超时。v1 先在网页侧解析缓冲下来的 SSE，不改原生。只有真机验证发现目标服务确实持续保持流打开时，再评估给桥加增量返回：新增流式 action，由原生分块回传数据；需要改壳并重签。
