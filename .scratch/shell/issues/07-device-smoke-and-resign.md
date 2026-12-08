# 07: 真机 MVP 冒烟 + 7 天续签

**What to build:** 在 iPhone 14 / iOS 16.1.1 上跑通完整 MVP 流程，并确认签名续期流程可用。

**Blocked by:** 03, 04, 06

**Status:** ready-for-agent

- [ ] 地址栏加载子应用、在多个子应用之间切换正常
- [ ] 返回/刷新、最近访问（含重启后持久化、点击打开）正常
- [ ] 网页调用 `open_external_link` 在 Safari 打开
- [ ] 网页经 `http_request` 跨域取到数据
- [ ] 子应用 Service Worker 离线时仍能打开（断网后重载）
- [ ] App-Bound Domains 在当前签名方式下仍生效（外域被拦）
- [ ] iLoader 安装后，7 天过期能重新签名续用
