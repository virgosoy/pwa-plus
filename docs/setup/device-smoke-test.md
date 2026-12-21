# 真机 MVP 冒烟测试 + 7 天续签

> 适用设备：**iPhone 14 / iOS 16.1.1**，设备主人手动执行。
> 记录日期：2026-12-09。
> 对应工单：`.scratch/shell/issues/07-device-smoke-and-resign.md`。
> 目标：走完 MVP 前 6 项验收，并验证第 7 项（重新签名续用）的**操作流程**；真实的 7 天到期事件需在 2026-12-16 前后复核。
> 2026-12-18 起，多实例保活、切换器与三个切换器设置的真机验收另见 `docs/setup/app-switcher-qa.md`（工单 `.scratch/app-switcher/issues/10-device-qa-and-docs.md`）。

---

## 0. 前置条件（2026-12-09 已核对）

- **CI**：commit `1c835f1`，run [48228300540](https://github.com/virgosoy/pwa-plus/actions/runs/48228300540)（`build-ios`）：`test-shell-core` 的 48 个用例通过，`build-unsigned-ipa` 成功；产物 `PwaPlus-unsigned-ipa`（未签名 IPA）。之后 master 上的最新成功 run 也可用，壳代码相同。
- **Pages**：run [48228300549](https://github.com/virgosoy/pwa-plus/actions/runs/48228300549)（`deploy-pages`）成功；`/pwa-plus/`、`/a/`、`/b/`、`/bridge/`、`/sw/`、`/sw/sw.js` 均返回 200。
- **本机 ShellCore**：48 个用例通过。
- **桥示例页**：代码已把默认 HTTP 地址改为国内可达的第三方 httpbin 镜像 `https://httpbin.ceshiren.com/anything`（已标注：仅用于无敏感数据演示）；`open_external_link` 保持中立的 `https://example.com`（不要求可达）。**需推送触发 `deploy-pages` 后才在线上生效**；部署前可在页面上手动填入下文的地址继续测试。

## 1. 准备

1. 下载最新 IPA：GitHub → Actions → `build-ios` → run 48228300540 → 底部 Artifacts → `PwaPlus-unsigned-ipa`（`.zip`）→ 解压得到 `PwaPlus-unsigned.ipa`。
2. 用 iLoader **Import IPA** 安装：步骤见 `docs/setup/ios-install-paths.md` 路径 4（登录 Apple ID → 选中设备 → 第 5 个按钮 Import IPA）。**覆盖安装即可，不要先删旧 App**（删除会清掉最近访问与 localStorage）。
3. 打开 App，确认自动恢复上次最近使用的实例（首次安装停在启动页，在地址栏输入 `/pwa-plus/a/` 打开后确认默认子应用出现）。

> 下面每节对应工单里的一个复选框。全部通过后，把结果记到第 9 节并回填工单。

---

## 2. 地址栏与多子应用

1. 地址栏输入 `/pwa-plus/b` → 点「打开」。
   - **预期**：显示「子应用 b」；地址栏同步为最终相对路径（GitHub Pages 会补成 `/pwa-plus/b/`）；最近访问出现该路径。
2. 输入 `/pwa-plus/a?from=smoke` → 打开。
   - **预期**：显示子应用 a；地址栏保留查询参数。
3. 依次输入以下非法值（每次点「打开」）：
   - `https://www.baidu.com/`（外域）
   - 空输入
   - `/pwa-plus/../a`（路径穿越）
   - `http://virgosoy.github.io/pwa-plus/a`（非 HTTPS）
   - **预期**：每次都在地址栏下方显示红字提示，**当前页面保留**，不白屏、不跳 Safari。
4. 在 a 页点「同域链接：切到子应用 b」。
   - **预期**：壳内跳转到 b，地址栏同步为 `/pwa-plus/b/`，**不**打开 Safari。
5. 共享存储：先在 a 页记下「共享 localStorage 计数」为 N（若已切到 b，用手指「返回」或地址栏回到 a）。
   - 切到 b：计数应为 N+1。
   - 切回 a：计数应为 N+2。
   - **预期**：a/b 共用同一份 localStorage（登录态共享的代理指标；cookie 也来自同一个 `WKWebsiteDataStore.default()`）。

## 3. 返回 / 刷新 / 最近访问

1. 从 App 切换器上滑彻底关闭 App，再重新打开（自动恢复上次所在实例；无恢复卡片时显示启动页）。
   - **预期**：尚未做任何跳转时，底部「返回」按钮禁用（或点按无效果）。
2. 在 a 页点同域链接到 b。
   - **预期**：「返回」按钮变为可用；点「返回」回到 a。
   - 点「前进」→ 回到 b；地址栏与最近访问同步。刷新后前进仍可用；在地址栏打开新路径后前进应禁用。
3. 在 a 页点「刷新」。
   - **预期**：页面重新加载（路径不变，localStorage 计数增加）。
4. 依次在地址栏打开 `/pwa-plus/a/`、`/pwa-plus/b/`、`/pwa-plus/bridge/`、`/pwa-plus/sw/`。
   - **预期**：最近访问条列出这些路径；最近打开的在最前；重复打开同一路径不产生重复项。
5. 从 App 切换器上滑**彻底关闭** App，再重新打开。
   - **预期**：最近访问列表仍在；启动时自动恢复的实例路径会被记为最近一项排到最前（这是预期行为），其余项的相对顺序不变。
6. 点最近访问里的 b 项（通常显示为 `/pwa-plus/b/`）。
   - **预期**：直接打开子应用 b，地址栏同步为该路径。

## 4. 桥：open_external_link

1. 地址栏打开 `/pwa-plus/bridge/`。
   - **预期**：页面顶部显示「壳内 — 桥可用」。
2. 点「在 Safari 打开 https://example.com」。
   - **预期**：Safari 启动；壳内页面保持不变；页面状态显示 ✅。
   - `example.com` 在国内可能打不开，Safari 显示空白/报错属正常——本条只验证 **Safari 被拉起**，不验证目标页可达。
3. 从 Safari 回到壳。
   - **预期**：壳仍停留在桥示例页，无崩溃。

## 5. 桥：http_request（跨域、GET/POST、超时）

1. 桥示例页 `http_request` 区。URL 默认应为 `https://httpbin.ceshiren.com/anything`（第三方 httpbin 镜像，**只用于无敏感数据演示，不要在这里传 token**）。若页面仍是旧部署的 `https://httpbin.org/anything`，手动改成前者。
2. 点「GET（自定义 header）」。
   - **预期**：status 200；输出 JSON 里回显的请求头包含 `"X-Demo": "pwa-plus"`。
3. 点「POST JSON」。
   - **预期**：status 200；输出里 `data` 为 `{"from":"pwa-plus",...}`，`Content-Type` 为 `application/json`。
4. **无 CORS 站点**：把 URL 改成 `https://www.baidu.com/`（或你自己的无 CORS 域名），点「GET」。
   - **预期**：status 200，输出为百度首页 HTML 文本。
   - 这是「绕过跨域」的关键证据：同一个地址在普通浏览器里会被 CORS 拦，壳内经原生 URLSession 能取到数据。可选：在电脑浏览器打开 `https://virgosoy.github.io/pwa-plus/bridge/`，用同一地址点 GET，会看到 `fetch` 因 CORS 失败。
5. **超时**：把 URL 改成 `https://192.0.2.1/`（RFC 5737 文档保留地址，不可路由），点「GET」。
   - **预期**：约 15 秒后显示 ❌ 超时/请求失败；页面不卡死、不崩溃。若当前网络立刻返回「不可达」，也是预期的失败 reject（「超时」路径本身另有单测覆盖）。
   - **不要用镜像的 `/delay/20`**：2026-12-09 实测该镜像把延迟截到约 10 秒（`/delay/20` 约 10.2s 返回 200），短于页面的 15 秒超时，所以会显示「完成」而不是超时——这是镜像行为，不是壳的 bug。`/delay/5` 则确实约 5.2s 返回。
6. **网络失败**：把 URL 改成 `https://nonexistent.invalid/`，点「GET」。
   - **预期**：很快显示 ❌（DNS/网络失败），页面不崩溃。
7. 说明：4xx/5xx 也会正常 resolve（显示 status），只有网络失败或超时才 reject；上述外部地址已于 2026-12-09 从开发机核验可达，若镜像不可达可换任意可达的 HTTPS 地址重试。默认镜像是第三方服务，测试数据不敏感；真实子应用请换成你自己的接口。镜像的 `/delay/N` 会把等待截到约 10 秒，不能用来触发 15 秒超时。

## 6. Service Worker 离线

1. 联网打开 `/pwa-plus/sw/`。
   - **预期**：「Service Worker」显示「✅ 已注册，scope=…」；记下「本页渲染于」时间。
2. 打开飞行模式（或同时关闭 Wi-Fi 与蜂窝）。
   - **预期**：页面「网络」在几秒内变为「离线」。
3. 点壳底部「刷新」。
   - **预期**：页面仍完整显示；SW 仍显示已注册；「本页渲染于」更新为刷新时刻。
4. 关闭飞行模式，恢复网络，再刷新一次页面应正常。

## 7. App-Bound Domains

1. 在 a 或 b 页点「外域链接（壳内应被拦截）」。
   - **预期**：壳内不跳转、Safari 不启动。（`example.com` 在国内可能不可达，但导航应在发请求前就被拦。）
2. 地址栏输入 `https://www.baidu.com/` → 打开。
   - **预期**：红字「只允许打开固定宿主 virgosoy.github.io，不能打开 www.baidu.com」；当前页保留。
3. 同域链接正常跳转（第 2 节已覆盖），说明拦截只针对外域。
4. 说明：壳的导航代理也会取消外域导航，所以单看「外域链接不跳」无法区分拦截来自代码还是 App-Bound。壳以 `limitsNavigationsToAppBoundDomains = true` 运行；§6 中 Service Worker 在固定宿主正常注册并在离线时兜底，是「App-Bound 模式下页面仍正常工作」的旁证。本条验证的是**当前签名方式没有破坏 ABD 配置**。

## 8. 7 天续签

App 于 2026-12-09 安装，免费账号 7 天到期约在 **2026-12-16**。

> 注意：§8.1 验证的是「覆盖安装/重新签名」的流程与数据保留，**不能**证明「过期后」的行为；真实到期事件必须在 2026-12-16 前后按 §8.2 复核。

### 8.1 现在验证流程（覆盖安装，不清数据）

1. 不删除 App；在地址栏打开 `/pwa-plus/a/`，记下「共享 localStorage 计数」（例如 N），并记下当前最近访问列表。
2. 电脑用 iLoader「Import IPA」重新安装同一份 `PwaPlus-unsigned.ipa`（或最新 artifact）。
3. 安装完成后打开 App。
   - **预期**：App 正常启动；最近访问仍在；a 页计数从 N 继续增加，而不是从 1 重来 → **覆盖安装保留数据**。
4. 若提示「无法验证 App」：设置 → 通用 → VPN 与设备管理 → 信任开发者证书；开发者模式保持开启即可。
5. 注意：用**与当前安装相同的 Apple ID** 续签。换 Apple ID（不同 Team）时覆盖安装可能失败，只能删除重装，本地数据会丢。

### 8.2 到期时的表现与续签（2026-12-16 前后复核）

- **表现**：App 图标变灰，或点击提示「无法验证 App」，或打开即退出（provisioning profile 过期）。
- **不要删除 App**：删除会清空 WKWebView 存储与 UserDefaults，最近访问/localStorage 都会丢。
- **续签 = 重新 Import IPA**（步骤同 8.1）；iLoader 重新签名后 7 天重新计时。
- 打开后按 8.1 第 3 步检查数据仍在。
- 若 iLoader 报 App ID 上限：等一周额度恢复，或改用 TrollStore（不在本工单范围）。

## 9. 结果记录

在工单 `.scratch/shell/issues/07-device-smoke-and-resign.md` 勾选对应项，并把实际结果/异常附在 Comments。建议记录：

| # | 验收项 | 结果 | 备注 |
|---|--------|------|------|
| 1 | 地址栏加载与多子应用切换 | ⬜ | |
| 2 | 返回/刷新、最近访问（持久化、点击打开） | ⬜ | |
| 3 | `open_external_link` 在 Safari 打开 | ⬜ | |
| 4 | `http_request` 跨域取到数据 | ⬜ | GET/POST/超时 |
| 5 | Service Worker 断网后重载 | ⬜ | |
| 6 | App-Bound Domains 外域被拦 | ⬜ | |
| 7 | 重新签名/覆盖安装（流程） | ⬜ | 过期事件需 2026-12-16 复核 |

## 10. MCP 桥测试（2026-12-10）

> 页面：`/pwa-plus/mcp/`（实现见 `web/mcp/`，决策见 ADR-0004）。
> 结论：**腾讯文档端点已通过**。桥能承载 legacy MCP，并能完成工具调用、拿回 JSON 结果。

### 10.1 已通过

- 端点：`https://docs.qq.com/openapi/mcp`（腾讯文档）。
- 代际：**legacy（2025-11-25）**。自动探测先发 `server/discover`，被拒后回退 `initialize`，判定正确。
- 鉴权：运行时填 `Authorization` header（值不写入仓库；日志打码）。
- 链路：`initialize` → `notifications/initialized` → `tools/list` → `tools/call`。
- 结果：工具调用成功，返回 JSON。
- 环境：iPhone 14 / iOS 16.1.1；壳内显示「桥可用」。

### 10.2 未覆盖

- **modern（2026-07-28）**：公开示例 `https://example-server.modelcontextprotocol.io/mcp` 需要 OAuth；本页 v1 不做 OAuth，未验证 modern。
- **SSE 响应**：本次服务端返回 JSON，未触发 `text/event-stream` 路径。
- **`x-mcp-header`**：本次工具未声明该参数。
- **内网 aoto 端点**：`http://` 仍被 ATS 拦截；需要 HTTPS 或 ATS 例外 + 重签。
- 腾讯会议：需要 `X-Tencent-Meeting-Token` + `X-Skill-Version` 两个 header；未记录通过结果。

### 10.3 复测步骤

1. 壳内打开 `/pwa-plus/mcp/`。
2. 端点填 `https://docs.qq.com/openapi/mcp`。
3. 「鉴权 header」填一行：`Authorization: <值>`（值从 `~/.mcp-inspector/mcp.json` 取，不要提交）。
4. 代际选「自动探测」，点「连接并列出工具」。
5. 预期：代际显示 legacy；工具列表出现；选一个工具调用，结果面板显示 JSON。
6. 日志里 `Authorization` 显示为 `•••`。

未填 header 时，服务器返回：

```json
{"error":"invalid_token","error_description":"Missing Authorization header"}
```

这是鉴权错误，不是桥错误；请求已经到达服务器。

---

## 故障回退

- 安装/信任/开发者模式：`docs/setup/ios-install-paths.md`。
- 白屏、CI、Pages：`docs/setup/troubleshooting.md`。
- 桥行为与限制：`docs/sub-app-development.md` §3、`docs/shell-restrictions.md`。
