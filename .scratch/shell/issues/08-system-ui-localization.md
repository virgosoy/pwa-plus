# 08: 壳内系统 UI 中文化（输入框长按菜单等）

**What to build:** 让壳内由系统提供的 UI（地址栏/网页输入框长按的拷贝/粘贴菜单、系统弹窗等）跟随中文显示。做法是给 App 声明 `zh-Hans` 本地化；不改网页、不改桥。

**Blocked by:** None

**Status:** ready-for-agent

## 背景

- 现象：壳顶部地址栏（SwiftUI `TextField`）和 `/pwa-plus/bridge/` 页的 URL 输入框（WKWebView 内 HTML input）长按菜单是英文。
- 原因：iOS 按「用户首选语言 ∩ App 声明的本地化」决定 App 语言（Apple QA1828）。App 当前只声明了英语（XcodeGen 默认 `developmentLanguage: en`，且 bundle 里没有 `zh-Hans.lproj`），所以 App 内系统 UI 回退英文。网页里的 `lang="zh"` 只影响网页内容，不影响原生菜单。
- 依据：Apple QA1828 *How iOS Determines the Language For Your App* —— iOS 在 App bundle 中查找与首选语言匹配的 `.lproj`；`CFBundleLocalizations` 用于没有 `.lproj` 的手动本地化；最后回退 `CFBundleDevelopmentRegion`。
- XcodeGen：项目选项为 `options.developmentLanguage`（默认 `en`）；`.lproj` 目录会被识别为 known region 并作为资源打包；默认 Info.plist 的 `CFBundleDevelopmentRegion = $(DEVELOPMENT_LANGUAGE)`。

## 方案

保持英语为开发/回退语言，新增中文声明：

1. `ios/App/zh-Hans.lproj/InfoPlist.strings`：让 bundle 里存在真实的 `zh-Hans.lproj`。
2. `ios/project.yml` 的 `info.properties` 增加 `CFBundleLocalizations: [zh-Hans, en]`（显式声明支持语言，补足元数据）。
3. CI 构建后校验 `PwaPlus.app` 中确实有 `zh-Hans.lproj` 且 Info.plist 含 `zh-Hans`，避免配置只在源码里、没进产物。

## 验收

- [ ] `project.yml` 声明 `CFBundleLocalizations`，且源码含 `zh-Hans.lproj`
- [ ] CI 校验通过：构建产物含 `zh-Hans.lproj` 且 `CFBundleLocalizations` 含 `zh-Hans`
- [ ] 中文系统真机：地址栏长按菜单为中文（拷贝/粘贴/全选/查询）
- [ ] 中文系统真机：bridge 页 URL 输入框长按菜单为中文
- [ ] 非中文设备仍回退英文（可选）

## Comments

- 2026-12-09：现象来自 07 真机验收。已核对 Context7（XcodeGen 的 `developmentLanguage` / `.lproj` 处理）与 Apple QA1828，按上述方案实现；需要重新构建 + iLoader 覆盖安装才能验证，属原生改动。
