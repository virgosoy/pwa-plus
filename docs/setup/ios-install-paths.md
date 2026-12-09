# iOS 装机方式参考：Sideloadly、iLoader 与 TrollStore

> 适用设备：**iPhone 14（A15 / arm64e），iOS 16.1.1**。个人自用。
> 记录日期：2026-12-04；2026-12-07 补充「找 IPA」「开发者模式」「iLoader 精确步骤」。
> 目的：把 `.ipa` 装到这台设备上的所有方式，供后续查阅。

---

## 0. 前提判断（先看这里）

- iPhone 14 = **A15 = arm64e**。
- iOS 16.1.1 在 TrollStore 官方支持区间：`14.0 beta 2 – 16.6.1, 16.7 RC (20H18), 17.0`。
- 16.0 beta 6 – 16.6.1 这一档，安装工具是 **`TrollInstallerX`**。
- **不需要**额外的 persistence helper 步骤（那步只针对 16.5.1 的 A15/A16、以及 16.6–16.6.1 的 A12+）。
- 特殊包 `TrollInstallerX-20D50.ipa` 只用于「黄色 iPhone 14 / 14 Plus 且系统为 16.3（20D50）」，本例**不用**，用标准版。
- 我们的 `PwaPlus-unsigned.ipa` 是**未签名包**：Sideloadly 会帮你签名，TrollStore 装的时候自己签。两者都能装未签名 IPA。

## 0.1 找 IPA（从 GitHub Actions 下载）

> 所有「电脑签名安装」路径（Sideloadly / iLoader）和 TrollStore，都要先拿到 `.ipa`。

1. 打开仓库 `github.com/virgosoy/pwa-plus` → 顶部 **Actions**。
2. 左侧选 **build-ios** → 点最新带**绿勾**的运行记录。
3. 拉到底部 **Artifacts** → 点 **`PwaPlus-unsigned-ipa`**（下载得到 `.zip`）。
4. 解压 → 得到 **`PwaPlus-unsigned.ipa`**。

- 命令行：`gh run download -n PwaPlus-unsigned-ipa`
- artifact 默认保留 90 天。该 ipa **未签名**，由安装工具在安装时签名。

## 0.2 开发者模式（iOS 16+，默认隐藏）

> 关键：开发者模式**默认不显示**，等设备被「开发设备」触发后才出现。**顺序是先装 app，再开它**，别先找开关。

1. 先用 Sideloadly / iLoader 把 app 装上。
2. 首次打开 app 时 iOS 提示需要开发者模式，此时设置里才会出现开关。
3. **设置 → 隐私与安全性 → 开发者模式**（在最下方「安全」一节、锁定模式下方）→ 打开 → **重启**。
4. 重启后解锁手机 → 点「打开」→ 输密码。

**看不到开关时依次试**：重启手机；解锁后再插拔 USB 并点信任；退出设置重新进；关 VPN、关专注模式；换 Sideloadly 装一次触发它。
高级：电脑用 libimobiledevice 的 `idevicedevmodectl reveal` 让菜单显形（真正开启仍需手动）。

## 装机路径总览

| 路径 | 需要电脑 | 有效期 | 适用场景 |
|---|---|---|---|
| **1. Sideloadly** | 是（Windows） | 7 天 | 快速测试，不装 TrollStore |
| **2. TrollStore（jailbreaks.app）** | 否 | 永久 | 长期自用，首选 |
| **3. TrollStore（PlumeImpactor）** | 是（Windows） | 永久 | 路径 2 失败时备用 |
| **4. iLoader（Import IPA）** | 是（Windows） | 7 天 | 只导入一个 IPA，不装 SideStore |

> 路径 1 和 4 都需要先做 **0.1 找 IPA** 和 **0.2 开发者模式**。

---

## 路径 1：Sideloadly（最快，Windows）

1. Windows 安装 **iTunes**（从 apple.com 下，不用 Microsoft Store 版）和 **Sideloadly**（sideloadly.io）。
2. USB 连 iPhone，手机上点「信任这台电脑」。
3. 打开 Sideloadly，把 `PwaPlus-unsigned.ipa` 拖进去。
4. 填 Apple ID，点 **Start**，按提示输密码 / 双重认证。
5. 手机上：**设置 → 通用 → VPN 与设备管理** → 信任开发者证书。
6. **开开发者模式**（iOS 16+ 必需）：设置 → 隐私与安全性 → **开发者模式** → 开 → 重启。
7. 主屏出现 `PwaPlus`，即可运行。**7 天后失效**，重签即可。

---

## 路径 2：TrollStore（免电脑，jailbreaks.app）

官方指南称 TrollInstallerX 当前在 jailbreaks.app 上有签名，可在手机上直接装。

1. iPhone 用 **Safari** 打开 **jailbreaks.app**。
2. 找到 **TrollInstallerX**，点安装。
3. 若提示不受信任：**设置 → 通用 → VPN 与设备管理** → 信任它。
4. 打开 **TrollInstallerX** → 点 **Install TrollStore**。
5. 若提示选一个 app 装 persistence helper → **选 `Tips`**（最不常用的那个）。
6. 若卡在 **"Exploiting Kernel"** → 重启设备后重来；若在选 app 前自动重启 → 再跑一次。
7. 主屏出现 **TrollStore** 即成功。

> 你的 16.1.1 在这一步之后就算装完，不需要额外的 helper 步骤。

---

## 路径 3：TrollStore（用电脑，PlumeImpactor）

路径 2 不行时用这条。步骤来自官方指南。

1. Windows 安装最新 **PlumeImpactor**（GitHub: khcrysalis/PlumeImpactor）和 iTunes。
2. USB 连 iPhone，信任电脑。
3. PlumeImpactor → **Settings → Sign In** → 登 Apple ID。
4. 把 `TrollInstallerX.ipa` 拖进 PlumeImpactor → 点 **Install**。
5. 手机上信任证书：设置 → 通用 → VPN 与设备管理。
6. **开开发者模式**：设置 → 隐私与安全性 → 开发者模式 → 开 → 重启。
7. 打开 TrollInstallerX → **Install TrollStore** → 若提示选 helper → 选 `Tips`。

---

## 路径 4：iLoader（只导入 IPA，源码查证）

> 结论来自源码：`src/App.tsx` 的设备面板有 5 个按钮，第 5 个 `app.import_ipa` 是纯 IPA 安装；`src/components/operations.ts` 里 `sideload` 动作与 `install_sidestore` 并列、互相独立。**不要点前 4 个**（那些会装 SideStore / LiveContainer）。

1. Windows 装 **iTunes**（提供 usbmuxd 驱动）。
2. USB 连 iPhone，**解锁**，点「信任这台电脑」。
3. 打开 iLoader。
4. 左侧栏**登录 Apple ID**（建议小号）。
5. 在 **Devices** 面板选中设备。
6. 点第 5 个按钮 **Import IPA**（中文界面可能标注为「导入 IPA」）。
7. 文件框选 `PwaPlus-unsigned.ipa`（只列 `.ipa`）。
8. 等进度走完 install。
9. 手机：设置 → 通用 → **VPN 与设备管理** → 信任证书。
10. 首次打开触发**开发者模式** → 按 0.2 开启 → 重启 → 打开。

- 仍受免费账号限制：**7 天过期、3 app、~10 App ID/周**。
- 打开**白屏**不是 iLoader 问题，是测试页没发到 `virgosoy.github.io/pwa-plus/a`（看 `deploy-pages` 工作流）。
- 支持渠道：idevice Discord / iLoader 自己的 GitHub Issues。

---

## 装好 TrollStore 之后：安装未签名 IPA

1. 打开 **TrollStore**。
2. 点右上角 **「+」** → **Install IPA File**。
3. 在「文件」里选 `PwaPlus-unsigned.ipa` → 装。
4. TrollStore 自己签名，**永久有效**，不受 7 天限制。

> 备选：在「文件」App 里长按 `.ipa` → 共享 → TrollStore。

---

## 常见问题

> 更完整的「失败回退」见 `docs/setup/troubleshooting.md`（CI 构建、Pages 部署、原型结论回退）。

- **找不到「信任」入口**：iOS 16 里在 **设置 → 通用 → VPN 与设备管理**（旧叫「描述文件与设备管理」）。
- **App 打不开、提示「无法验证」**：多半是没信任证书，或没开开发者模式（iOS 16+）。
- **jailbreaks.app 打不开 / 没签名**：改用路径 3（PlumeImpactor）。
- **卡在 Exploiting Kernel**：正常现象，重启重来即可。
- **别信假站**：只认 `opa334/TrollStore` 官方仓库、`ios.cfw.guide`、`alfiecg24/TrollInstallerX`。网上「TrollStore 支持 iOS 18/26/27」的都是骗局。
- **找不到开发者模式**：iOS 16 默认隐藏，先装 app 触发，见 0.2 一节。
- **iLoader 找不到 Import IPA**：它是一排 5 个按钮里的**第 5 个**，前 4 个是装 SideStore / LiveContainer。
- **装之前**建议先 iCloud 或 iTunes 备份一次。
- **7 天到期怎么办**：**不要删除 App**（会丢最近访问/localStorage）；用同一 Apple ID 在 iLoader 里重新 Import IPA 覆盖安装即可，7 天重新计时。完整步骤与数据保留检查见 `docs/setup/device-smoke-test.md` §8。

## 来源

- TrollStore README：https://github.com/opa334/TrollStore
- 安装方法选择表：https://ios.cfw.guide/installing-trollstore/
- TrollInstallerX 步骤：https://ios.cfw.guide/installing-trollstore-trollinstallerx/
- TrollInstallerX 发布：https://github.com/alfiecg24/TrollInstallerX/releases
- PlumeImpactor：https://github.com/khcrysalis/PlumeImpactor/releases
- jailbreaks.app：https://jailbreaks.app
- Sideloadly：https://sideloadly.io
- iLoader README：https://github.com/nab138/iloader
- iLoader 源码 operations.ts（sideload 动作）：https://github.com/nab138/iloader/blob/main/src/components/operations.ts
- iLoader 源码 App.tsx（第 5 个按钮 import_ipa）：https://github.com/nab138/iloader/blob/main/src/App.tsx
- 开发者模式（Apple 论坛）：https://developer.apple.com/forums/thread/716697
