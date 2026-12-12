# 请求：`http_request` 支持按响应字符集解码（GB18030 / 新浪行情）

日期：2026-12-11
提出方：stock-app 子应用（`https://virgosoy.github.io/stock-app/`）
适用：pwa-plus 壳（WKWebView，iPhone 14 / iOS 16.1.1）
状态：已关闭（代码已实现；真机 E2E 归入工单 05，使用 `/pwa-plus/charset/` 验收页）

## 背景

stock-app 需要多路 A 股行情源。新浪行情在桌面浏览器可直接使用：

```http
GET https://hq.sinajs.cn/list=sh600519,sh000001,sz399001,sz399006
Referer: https://finance.sina.com.cn/
User-Agent: <浏览器 UA>
```

2026-12-11 实测响应：

```http
HTTP/1.1 200 OK
Content-Type: application/javascript; charset=GB18030
Content-Length: 463
```

```js
var hq_str_sh600519="贵州茅台,1538.680,1525.520,1542.000,...";
```

- body 为 **GB18030**（「贵州茅台」的字节是 `B9 F3 D6 DD C3 A9 CC A8`），不是 UTF-8。
- 缺少 `Referer` 或浏览器 UA 会返回 403。
- 桥的 `http_request` 允许网页自定义 header，所以 Referer/UA 不是问题；**唯一卡点是编码**。

## 当前失败点

桥（ADR-0002）把响应 body 一律按 **UTF-8** 解码，非 UTF-8 直接 reject。于是：

| 环境 | 结果 |
|---|---|
| 桌面浏览器 `fetch().text()` | 按 `Content-Type` 的 charset 解码，正常 |
| 壳内 `http_request` | 同一响应 reject / 乱码，新浪不可用 |
| 东财、腾讯 JSON 等 UTF-8 源 | 壳内正常 |

这是纯粹的桥解码差异，不是网络、CORS 或 ATS 问题（Sina 是 HTTPS）。

## 请求的能力

**优先方案：按响应 `Content-Type` 的 charset 解码文本响应。**

- 识别 `charset=GB18030` / `GBK` / `UTF-8`（大小写不敏感，允许引号）。
- charset 缺省或未知时回退 UTF-8。
- 非文本类型（图片、二进制等）维持现状（reject 或返回明确错误）。

**可选增强：请求里允许显式指定编码**，作为页面覆盖：

```js
callNative("http_request", {
  method: "GET",
  url: "https://hq.sinajs.cn/list=sh600519",
  headers: { Referer: "https://finance.sina.com.cn/" },
  encoding: "gb18030"   // 新增，可选；缺省按上面的 charset 规则
});
```

建议优先级：`encoding` 显式值 > 响应 `Content-Type` 的 charset > UTF-8。

## 验收标准

- 壳内请求 `hq.sinajs.cn/list=sh600519,sh000001,sz399001,sz399006`，state 200，`body` 中的股票名正确（`贵州茅台`、`上证指数`）。
- 东财 `push2.eastmoney.com/api/qt/ulist.np/get?...`、腾讯 `web.ifzq.gtimg.cn/...` 等 UTF-8 源行为不变。
- 图片/二进制响应仍按原规则拒绝，不引入「乱码式成功」。
- 返回结构仍是 `{ status, headers, body }`，不破坏现有网页。
- 非法/不支持的 `encoding` 值要 reject，且错误信息能区分「编码不支持」与「网络失败」。
- 超时、不转发 cookie、不走 HTTP 缓存等既有语义不变。

## iOS 实现提示

- 不要用 `String(data:encoding:.utf8)` 硬解码；GB18030 需要：

```swift
let cfEncoding = CFStringConvertEncodingToNSStringEncoding(
    CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
)
let text = String(data: data, encoding: String.Encoding(rawValue: cfEncoding))
```

- 从 `HTTPURLResponse.value(forHTTPHeaderField: "Content-Type")` 解析 `charset` 参数。
- 编码名做白名单（`utf-8`、`gb18030`、`gbk`、`big5` 等），不要接受任意 IANA 名称。
- 单测：用一段已知 GB18030 字节 fixture 断言解码；再测 charset 缺省回退 UTF-8。
- 真机 E2E：在壳里打开 stock-app 的行情页，确认中文名与时间戳正常。

## 为什么值得做

- 新浪行情与新浪 suggest 搜索都是 GB18030/GBK；**腾讯批量行情 `qt.gtimg.cn/q=` 也是 GBK**（单请求最多可带 200 只）。壳内目前只能解 UTF-8，因此这些源全部不可用。
- 东财 `push2.eastmoney.com/api/qt/ulist/get` 是 UTF-8、CORS `*`、单请求最多 100 只，可作为主源；支持 GB18030/GBK 后，腾讯 200 只/请求和新浪成为两个独立备源，显著降低单点依赖（东财的 `.np` 路径在部分地区会重置 TLS）。
- 只涉及解码，不扩大桥的能力面：不新增网络访问权限、不新增原生 API；仍受 App-Bound Domains 与 ATS 约束（HTTPS）。
- 桌面浏览器今天已经能用新浪/腾讯（`<script charset="gbk">` 或 `TextDecoder('gbk')`），壳内不能用是纯粹的桥解码差异；修复后桌面/壳行为一致。

## 如果决定不做

- stock-app 将以东方财富为主源、腾讯 UTF-8 JSON 为备源，新浪仅作桌面调试源。
- 请把该限制记录到 `docs/shell-restrictions.md` 或 `draft.md`，避免以后重复踩坑。
