# 故障排查与失败回退（pwa-plus）

> 记录本项目在 **CI 构建 / Pages 部署 / 设备安装 / 原型验证** 各环节的失败现象与递补方案，供后续查阅。
> 日期：2026-12-07。

---

## 1. CI 构建（`build-ios`，xcodebuild）

### 现象：`process completed with exit code 65`
- **含义**：`exit code 65` 只是 `xcodebuild` 的通用失败码，真正原因在日志更上面带 **`error:`** 的行。
- **已遇到过并已修复的原因**：**缺少 `@main` 入口**。XcodeGen 不会像 Xcode 模板那样生成 `App.swift`，没有入口点 → 链接失败 → 65。修复：在 App 入口文件（原型 `AppShell.swift`；正式壳 `ios/App/PwaPlusApp.swift`）补 `@main struct ...: App`。
- **其他已排除的隐患**：
  - `Info.plist` 落在 `sources` 目录里会被当资源重复打包 → 已移到 sources 外（`info.path`）。
  - 缺显式共享 scheme → `xcodebuild -scheme` 找不到 → 已在 `project.yml` 声明 scheme。
- **回退**：如果 CI 反复失败且日志难读，本地用 Mac + Xcode 直接打开 `ios/PwaPlus.xcodeproj` Run，先把编译问题定位掉，再回到 CI。
- **已遇到过：任务排队 15 分钟后被取消，没有任何 step**。注解为 `The job was not acquired by Runner of type hosted`，原因是 `macos-latest`（macOS 26 arm64）容量紧张。修复：测试 job 改到 `ubuntu-24.04`（自带 Swift），构建 job 改到 Intel 的 `macos-15-intel`。

## 2. Pages 部署（`deploy-pages`）

- **前提**：**Settings → Pages → Build and deployment → Source** 必须选 **GitHub Actions**（不是 Deploy from a branch），否则工作流不会上线。

### 现象：`Branch "..." is not allowed to deploy to github-pages due to environment protection rules.`
- **原因**：`github-pages` 环境自带「部署分支保护规则」，默认只放行默认/受保护分支。
- **回退（一次性）**：**Settings → Environments → `github-pages` → Deployment branches → `All branches`**（或新增当前分支的规则）→ 回到失败 run 点 **Re-run failed jobs**。
- **长期做法**：产品化后从 `master`（默认分支）部署，就不用改这条规则。
- **验证成功**：浏览器打开 `https://virgosoy.github.io/pwa-plus/a/`，能显示「默认子应用已加载」即部署成功。

## 3. 设备安装（Sideloadly / iLoader / TrollStore）

- **开发者模式看不到**：iOS 16 默认隐藏，**先装 app 再出现**。完整排查见 `docs/setup/ios-install-paths.md` 的 0.2。
- **iLoader 找不到 Import IPA**：它是设备面板 **5 个按钮里的第 5 个**（前 4 个装 SideStore / LiveContainer）。实在找不到就直接**改用 Sideloadly**。
- **jailbreaks.app 装不上 / 没签名** → 改走 **PlumeImpactor**（安装文档路径 3）。
- **卡在 "Exploiting Kernel"** → 正常现象，重启重来。
- **App 打不开 / 提示「无法验证」** → 信任证书（设置 → 通用 → VPN 与设备管理）+ 打开开发者模式。
- **App 打开白屏** → 不是安装问题，是默认页没发到 Pages（看第 2 节）。

## 4. 原型验证结论的回退（关键）

当前假设（ADR-0001）：**App-Bound Domains 下，Service Worker 离线 + JS 桥可以共存**。

**若 E1（SW 离线）或 E2（桥）FAIL：**
- 离线改走**原生 `WKURLSchemeHandler`**（自定义 scheme 从本地供离线资源，不能拦 http/https）。
- 桥的注入点需重新验证。
- **ADR-0001 需重开**，或被新 ADR 取代。

详见 `prototype/app-bound-domains-sw/TEST-PLAN.md` 的「记录与回流」。

---

## 交叉引用

- 设备安装全流程：`docs/setup/ios-install-paths.md`
- 原型测试计划：`prototype/app-bound-domains-sw/TEST-PLAN.md`
- 首个架构决策：`docs/adr/0001-fixed-host-list-no-arbitrary-url.md`
- 一手来源研究：`docs/research/pwa-plus-technical-facts.md`
