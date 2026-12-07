# 离线由子应用自己的 Service Worker 负责，壳不做原生预取

每个子应用用 Service Worker 缓存自身资源；壳不下载、不缓存子应用内容，也不使用原生预取或内置包。这样壳保持简单、无需服务器，且已在真机验证可用。

## Considered Options

- 原生预取 / 内置包：能提供更可靠的离线，但要把页面从本地 scheme 加载，会改变 origin、可能影响 SW 与 cookie，并显著增加壳复杂度。v1 放弃。

## Consequences

- 离线不是绝对保证：iOS 可能驱逐 Service Worker 缓存，联网后可自愈。
- 若某个子应用要求「断网必定可开」，需重新评估并引入原生预取。
