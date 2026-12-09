# 07: 真机 MVP 冒烟 + 7 天续签

**What to build:** 在 iPhone 14 / iOS 16.1.1 上跑通完整 MVP 流程，并确认签名续期流程可用。

**Blocked by:** 03, 04, 06

**Status:** ready-for-human

- [x] 地址栏加载子应用、在多个子应用之间切换正常
- [x] 返回/刷新、最近访问（含重启后持久化、点击打开）正常
- [x] 网页调用 `open_external_link` 在 Safari 打开
- [x] 网页经 `http_request` 跨域取到数据
- [x] 子应用 Service Worker 离线时仍能打开（断网后重载）
- [x] App-Bound Domains 在当前签名方式下仍生效（外域被拦）
- [ ] iLoader 安装后，7 天过期能重新签名续用

## Comments

- 2026-12-09：冒烟前置已就绪，等待真机执行。
  - CI：run 48228300540（commit `1c835f1`）的 `test-shell-core`（48 用例）与 `build-unsigned-ipa` 均成功，产物 `PwaPlus-unsigned-ipa`；Pages run 48228300549 成功，`/a/`、`/b/`、`/bridge/`、`/sw/`、`/sw/sw.js` 均 200。本机 `swift test` 48 用例通过。
  - 冒烟手册：`docs/setup/device-smoke-test.md`（7 项逐步操作、预期结果、失败回退、续签流程与数据保留检查）。
  - 测试可达性修复：桥示例页默认 HTTP 地址改为国内可达的第三方 httpbin 镜像 `https://httpbin.ceshiren.com/anything`（已标注仅用于无敏感数据演示）；`open_external_link` 保持中立的 `https://example.com`（不要求可达）。属于网页改动，推送后由 `deploy-pages` 生效，无需重编壳。
  - 安全说明：示例请求不转发 cookie、不带登录态，响应只作文本显示；镜像运营方能看到设备 IP/UA 与示例数据，因此不要用示例页传 token。原 `httpbin.org` 同为第三方服务，本次仅是换成可达镜像。
  - 待真机：按手册第 2–7 节执行并回填勾选；第 8 节先验证覆盖重装/数据保留流程，真实的 7 天到期事件预计 2026-12-16（以 12-09 安装计），届时按 §8.2 复核后勾选。
- 2026-12-09：真机冒烟 1–6 通过（iPhone 14 / iOS 16.1.1，产物 run 48310217085、commit `6304371`），已勾选 1–6。唯一异常是「超时」步骤：
  - `https://httpbin.ceshiren.com/delay/20` 约 10 秒返回 200「完成」，不是壳的 bug——curl 实测该镜像把延迟截到最多约 10 秒（`/delay/20` ≈10.2s，`/delay/5` ≈5.2s），短于页面 15s 超时。
  - 手册已改用 `https://192.0.2.1/`（RFC 5737 不可路由，本机实测连接 >21s 才失败）触发 15s 超时；若网络立即报不可达，也属于预期的失败 reject（`URLError.timedOut` 另有单测覆盖）。
  - 第 7 项续签仍未测，保持未勾；2026-12-16 前后复核真实到期后续签。
