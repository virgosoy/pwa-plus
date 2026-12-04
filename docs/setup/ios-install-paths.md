# iOS 装机方式参考：Sideloadly 与 TrollStore

> 适用设备：**iPhone 14（A15 / arm64e），iOS 16.1.1**。个人自用。
> 记录日期：2026-12-04。
> 目的：把 `.ipa` 装到这台设备上的所有方式，供后续查阅。

---

## 0. 前提判断（先看这里）

- iPhone 14 = **A15 = arm64e**。
- iOS 16.1.1 在 TrollStore 官方支持区间：`14.0 beta 2 – 16.6.1, 16.7 RC (20H18), 17.0`。
- 16.0 beta 6 – 16.6.1 这一档，安装工具是 **`TrollInstallerX`**。
- **不需要**额外的 persistence helper 步骤（那步只针对 16.5.1 的 A15/A16、以及 16.6–16.6.1 的 A12+）。
- 特殊包 `TrollInstallerX-20D50.ipa` 只用于「黄色 iPhone 14 / 14 Plus 且系统为 16.3（20D50）」，本例**不用**，用标准版。
- 我们的 `ABTest-unsigned.ipa` 是**未签名包**：Sideloadly 会帮你签名，TrollStore 装的时候自己签。两者都能装未签名 IPA。

## 三条路径总览

| 路径 | 需要电脑 | 有效期 | 适用场景 |
|---|---|---|---|
| **1. Sideloadly** | 是（Windows） | 7 天 | 快速测试，不装 TrollStore |
| **2. TrollStore（jailbreaks.app）** | 否 | 永久 | 长期自用，首选 |
| **3. TrollStore（PlumeImpactor）** | 是（Windows） | 永久 | 路径 2 失败时备用 |

---

## 路径 1：Sideloadly（最快，Windows）

1. Windows 安装 **iTunes**（从 apple.com 下，不用 Microsoft Store 版）和 **Sideloadly**（sideloadly.io）。
2. USB 连 iPhone，手机上点「信任这台电脑」。
3. 打开 Sideloadly，把 `ABTest-unsigned.ipa` 拖进去。
4. 填 Apple ID，点 **Start**，按提示输密码 / 双重认证。
5. 手机上：**设置 → 通用 → VPN 与设备管理** → 信任开发者证书。
6. **开开发者模式**（iOS 16+ 必需）：设置 → 隐私与安全性 → **开发者模式** → 开 → 重启。
7. 主屏出现 `ABTest`，即可运行。**7 天后失效**，重签即可。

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

## 装好 TrollStore 之后：安装未签名 IPA

1. 打开 **TrollStore**。
2. 点右上角 **「+」** → **Install IPA File**。
3. 在「文件」里选 `ABTest-unsigned.ipa` → 装。
4. TrollStore 自己签名，**永久有效**，不受 7 天限制。

> 备选：在「文件」App 里长按 `.ipa` → 共享 → TrollStore。

---

## 常见问题

- **找不到「信任」入口**：iOS 16 里在 **设置 → 通用 → VPN 与设备管理**（旧叫「描述文件与设备管理」）。
- **App 打不开、提示「无法验证」**：多半是没信任证书，或没开开发者模式（iOS 16+）。
- **jailbreaks.app 打不开 / 没签名**：改用路径 3（PlumeImpactor）。
- **卡在 Exploiting Kernel**：正常现象，重启重来即可。
- **别信假站**：只认 `opa334/TrollStore` 官方仓库、`ios.cfw.guide`、`alfiecg24/TrollInstallerX`。网上「TrollStore 支持 iOS 18/26/27」的都是骗局。
- **装之前**建议先 iCloud 或 iTunes 备份一次。

## 来源

- TrollStore README：https://github.com/opa334/TrollStore
- 安装方法选择表：https://ios.cfw.guide/installing-trollstore/
- TrollInstallerX 步骤：https://ios.cfw.guide/installing-trollstore-trollinstallerx/
- TrollInstallerX 发布：https://github.com/alfiecg24/TrollInstallerX/releases
- PlumeImpactor：https://github.com/khcrysalis/PlumeImpactor/releases
- jailbreaks.app：https://jailbreaks.app
- Sideloadly：https://sideloadly.io
