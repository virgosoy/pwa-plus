# draft — 开发实现回退与硬约束（pwa-plus）

> 草稿：只记录「写代码 / 实现壳」相关的回退方案与硬约束。
> 装机、Pages 部署类回退见 `docs/setup/troubleshooting.md`；安装流程见 `docs/setup/ios-install-paths.md`。
> 日期：2026-12-07。

---

## A. 构建层（CI / XcodeGen）

| 现象 | 根因 | 回退 / 修复 |
|---|---|---|
| `exit code 65` | 缺 `@main` 入口（XcodeGen 不生成 Xcode 模板的 `App.swift`） | 在 `AppShell.swift` 补 `@main struct ...: App`。**已修** |
| 构建报 Info.plist 重复 | `Info.plist` 生成在 `sources` 目录内，被当资源重复打包 | `project.yml` 的 `info.path` 放到 sources 外。**已修** |
| `xcodebuild -scheme` 找不到 scheme | 未声明共享 scheme | `project.yml` 显式声明 `schemes`。**已修** |
| CI 日志难读、反复失败 | — | 本地 Mac 打开 `ABTest.xcodeproj` 直接 Run，先定位编译错误 |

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

## F. grilling 第一轮决策（2026-12-07）

- **签名**：v1 **暂用 iLoader**（免费 Apple ID，7 天）；TrollStore 后续按需再评估。暂定，非 ADR。
- **子应用管理**：v1 = **运行时输入相对路径**（同域，拼到 `https://virgosoy.github.io`）；**manifest（`apps.json`）驱动**=后续考虑。
- **部署**：v1 = **每个子应用一个仓库**（各自 Pages 站点 `virgosoy.github.io/<repo>/`）；**单仓库多子路径**=后续考虑。
- **数据隔离**：待定（Q4 未回答）。
- **桥能力**：用户已构思，待列出具体清单。
- **ADR-0001 待收窄**：措辞改为「宿主固定，路径可运行时输入」，避免与「运行时输入相对路径」冲突。
