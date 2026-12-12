# pwa-plus 桥响应字符集 — Spec

Status: implemented（真机 E2E 待验）

## Problem

子应用通过 `http_request` 读取新浪、腾讯等 GB18030 / GBK 文本源时，桥一律按 UTF-8 解码，非 UTF-8 直接 reject；同一响应在桌面浏览器 `fetch().text()` 里正常，因为浏览器按 `Content-Type` 的 charset 解码。来源：`docs/handoff/sina-gb18030-http-request.md`。

## Solution

响应 body 按 `Content-Type` 的 `charset` 解码：

- 白名单：UTF-8、GB18030、GBK、GB2312、Big5（大小写不敏感，允许引号与空格）。
- 缺省或未知 charset → 回退 UTF-8。
- 请求侧不新增 `encoding` 参数；桥的 action、`{ status, headers, body }` 结构、超时、不碰 cookie、不用 HTTP 缓存的语义都不变。
- 二进制仍靠「无法解码」reject，不新增 MIME 类型判断。

## Decisions

- 只做自动识别（2026-12-12 用户定案）；显式 `encoding` 覆盖不在本期。
- GBK / GB2312 按 GB18030 解码（GB18030 是超集）。
- charset 解析放 `ShellCore.HTTPTextEncoding`（纯 Foundation，Ubuntu 可单测）；字节解码放 App 层 `URLSessionHTTPClient`，走 CoreFoundation `GB_18030_2000` / `big5`，真机验收。
- 未列入白名单的 charset 回退 UTF-8，不 reject。

## Testing

- ShellCore 单测：charset 参数解析、别名、引号/大小写/空格、其他参数与引号内分号、缺省与未知回退、`displayName`。
- App 层实际解码与真机 E2E（壳内请求新浪行情，`贵州茅台` / `上证指数` 正确）不在单测范围。

## Out of Scope

- 显式 `encoding` 请求参数。
- 流式 / 增量响应。
- 任意 IANA 字符集；按 MIME 类型额外区分文本与二进制。
