# 原生测试壳：建工程步骤

## 1. 建 Xcode 工程

macOS 上 Xcode → File → New → Project → iOS → App（Interface 选 **SwiftUI**，Language 选 **Swift**）。Product Name 随意（如 `ABTest`），Bundle Identifier 如 `com.example.abtest`。

## 2. 放文件

用 `AppShell.swift` 的内容替换自动生成的 `ContentView.swift`。地址已指向 `https://virgosoy.github.io/pwa-plus/`；如需换人/换仓库，改 `base`、`appA`、`appB` 三个常量即可。

## 3. 配 Info.plist

在 `Info.plist` 加这个键（类型 Array of String）：

```xml
<key>WKAppBoundDomains</key>
<array>
    <string>virgosoy.github.io</string>
</array>
```

注意：值必须是**注册域**，不含 `https://`、不含路径。

## 4. 签名 + 跑

Signing & Capabilities → 勾选 Automatically manage signing → Team 选你的免费个人 Apple ID → 连上 iPhone（iOS 16.1.1）→ Run。

免费账号首次会自动建 provisioning profile（7 天有效，跑测试足够）。

## 5. 顺序提醒

先按 `TEST-PLAN.md` 把 `web/` 部署到 GitHub Pages，再跑壳，否则壳会导航失败。
