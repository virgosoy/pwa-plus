# TEST-PLAN：App-Bound Domains + SW + 桥

跑之前：把 `web/` 部署到 GitHub Pages 一个仓库下，且保证 `a/` 和 `b/` 两个子目录各有一份 `index.html` + `sw.js`（内容相同即可，用来测「一个域覆盖多子路径」）。两处内容都要把相对路径对得上（`./sw.js`）。

| # | 实验 | 步骤 | 通过判据 | 结果 |
|---|------|------|---------|------|
| E1 | SW 离线 | 壳点「子应用 a」→ 等 SW 显示「✅ 已注册」→ 开飞行模式 → 点「重载」 | 页面仍完整显示（不是白屏/无法连接） |  |
| E2 | 桥 | 在「子应用 a」点「调用原生桥」 | 弹出系统弹窗「桥通了 ✅」 |  |
| E3 | 子路径覆盖 | 壳点「子应用 b」，重复 E1（注册+飞行模式重载）和 E2（点桥） | b 路径同样 SW 离线成功 + 桥弹窗 |  |
| E4 | 域外拦截 | 壳点「外域(应被拦)」 | 导航失败/页面不加载（Xcode 控制台出现 didFailProvisionalNavigation 日志） |  |

## 可选对照组

若想确认离线是 SW 干的、不是普通 HTTP 缓存：临时删掉 Info.plist 里的 `WKAppBoundDomains`（或把 `limitsNavigationsToAppBoundDomains` 设成 false）再跑 E1，预期 SW 注册失败、离线白屏。对比后即可证明 SW 是被 App-Bound Domains 解锁的。

## 安装方式对结果的影响

E1 其实一次测了两件事：(a) App-Bound Domains 能否解锁 SW；(b) 它在 **TrollStore 的永久签名**下是否照样生效（App-Bound Domains 依赖 codesigning 元数据，理论上可能受伪签名影响）。

若走 GitHub Actions 无签名构建 + TrollStore 安装，建议同一台机器再补一组对照：用 Mac/Xcode 免费账号**直装**同一壳跑一遍 E1。两组装法结果一致 → 可放心用 TrollStore；不一致 → 记录差异，离线方案要单独评估。

## 记录与回流

- 每项填 PASS/FAIL，附一句现象（尤其 FAIL 时的报错文案 / Xcode 控制台日志）。
- E1+E2 都 PASS → ADR-0001「固定清单」成立，进 `/grill-with-docs` 定壳实现。
- 任一 FAIL → 离线退回原生 `WKURLSchemeHandler` 预取，桥的注入点需另测。
