# 01: `http_request` 按响应 charset 解码

**What to build:** `http_request` 不再一律按 UTF-8 解码响应 body：从响应 `Content-Type` 的 `charset` 参数识别白名单编码（UTF-8 / GB18030 / GBK / GB2312 / Big5）；缺省或未知 charset 回退 UTF-8。其余语义不变：`{ status, headers, body }` 结构、超时、不转发 cookie、不用 HTTP 缓存、二进制仍 reject。来源：`docs/handoff/sina-gb18030-http-request.md`。

**Blocked by:** None

**Status:** ready-for-agent

- [x] `ShellCore` 纯逻辑 `HTTPTextEncoding.resolve(contentType:)`：解析 `charset` 参数（参数名大小写不敏感、允许引号与空格、允许其他参数）；白名单别名映射到 `.utf8` / `.gb18030` / `.big5`；缺省或未知 → `.utf8`；单测覆盖
- [x] App `URLSessionHTTPClient` 按解析结果选择 `String.Encoding`：UTF-8 直接用；GB 系用 CoreFoundation `GB_18030_2000`；Big5 用 CoreFoundation `big5`；解码失败错误信息带 charset
- [x] 东财 / 腾讯 UTF-8 JSON 等既有源行为不变；图片与二进制仍 reject，不出现「乱码式成功」
- [x] 更新 `docs/sub-app-development.md` 中「响应 body 按 UTF-8 解码」的说明
- [x] 不新增显式 `encoding` 请求参数；不改桥的 action 与返回结构
- [x] 真机 E2E：工单 05 中打开 `/pwa-plus/charset/`，四个用例全通过

## Comments

- 2026-12-12：已实现。`ShellCore.HTTPTextEncoding.resolve(contentType:)` 解析 `Content-Type` 的 charset（参数名大小写不敏感、允许引号/空格/其他参数、引号内分号不拆分），白名单 UTF-8 / GB18030 / GBK / GB2312 / Big5，缺省或未知回退 UTF-8；GBK 与 GB2312 按 GB18030 解码。App `URLSessionHTTPClient` 用 CoreFoundation `GB_18030_2000` / `big5` 选择 `String.Encoding`，解码失败错误信息带目标编码。未加显式 `encoding` 参数；`Bridge`、返回结构与 session 语义未动。文档更新 `docs/sub-app-development.md` 与 `docs/shell-restrictions.md`。评审后移除了超出白名单的 `x-gbk` / `big5-hkscs` 别名（后者映射到普通 Big5 会丢 HKSCS 字符），`displayName` 收到枚举上。`swift test` 68 项全过；App 文件 D / SPI 两种条件 parse 通过；真机解码待验收。
- 2026-12-12：新增 `web/charset/` 验收页（部署到 `/pwa-plus/charset/`）：壳内可运行四个用例——新浪 GB18030（带 Referer / 浏览器 UA，断言「贵州茅台」「上证指数」）、腾讯 `qt.gtimg.cn` GBK（断言「贵州茅台」）、腾讯 ifzq UTF-8 JSON（断言 `"code":0`）、PNG（应 reject）；页面自动显示 ✅/❌ 与原始 status/headers/body。普通浏览器打开时提示需在壳内并禁用按钮。真机执行并入工单 05；Sina handoff 已关闭。
- 2026-12-14：真机验收通过（A/ReleaseSPI，构建 e656812 / v0.3.0）。`/pwa-plus/charset/` 四个用例全 ✅：新浪 GB18030 返回 200，body 含「贵州茅台」「上证指数」（响应带 gzip，URLSession 自动解压）；腾讯 `qt.gtimg.cn` GBK 返回 200，中文正确；腾讯 ifzq UTF-8 JSON 返回 200，含 `"code":0`；PNG 被拒绝，错误为 `HTTP request failed: The response body could not be decoded as UTF-8.`。
