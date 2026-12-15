# 01: ShellCore 实例模型、LRU 与设置模型

**What to build:** 在 `ShellCore` 实现纯 Swift 的实例会话模型、LRU 淘汰、设置模型、会话持久化模型与协议；不依赖 WebKit/UIKit。

**Status:** ready-for-agent

- [x] `Instance` 模型：id、入口相对路径、最近加载相对路径、标题、图标（可空）、同入口路径创建序号、最近使用顺序、状态（`running` / `evicted` / `notOpen`）
- [x] 卡片按最近使用倒序；任何激活更新最近使用顺序
- [x] 序号：同一入口相对路径按创建顺序分配 `#1`、`#2`…；存活期间不变；关闭后不复用；持久化序号计数
- [x] 状态转换：新建、切换到运行中、复用占位（`evicted` / `notOpen` → `running`，加载最近加载相对路径，无效/非固定宿主回退入口路径）、显式新建同路径实例
- [x] 打开规则：地址栏查询同路径全部运行中实例（按最近使用排序）；最近访问点按（运行实例切换 / 占位复用 / 新建）与长按（强制新建）
- [x] 页内导航更新当前实例的最近加载相对路径与标题；不产生新卡片
- [x] LRU：运行中实例超过保留个数时回收最久未使用且非当前实例（状态变为 `evicted`，保留卡片）；调低个数立即回收超出部分
- [x] 关闭：删除卡片；关闭当前激活其余运行实例里最近使用的一个；无运行实例时进入启动页状态；不影响最近访问
- [x] 占位数量不设上限；只有手动关闭才移除
- [x] 会话持久化模型与协议：只输出非删除卡片（id、入口路径、序号、序号计数、最近加载路径、标题、最近使用顺序）；恢复时全部转为 `notOpen`
- [x] `AppSettings` 模型：切回恢复输入焦点默认开；保留实例个数默认 4、夹取 1~6；重启保留切换器截图默认关；注入存储协议实现持久化
- [x] XCTest 覆盖以上外部行为；不依赖 WebKit/UIKit；`ios/ShellCore` 既有测试全部通过

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-15：已实现。`ShellCore` 新增 `Instance`/`InstanceState`、`AddressBarOpenOutcome`、`SessionSnapshot`/`SessionStorage`、`InstanceSession` 与 `AppSettings`/`AppSettingsValues`/`AppSettingsStorage`。覆盖 MRU 卡片排序、同路径序号计数（关闭后不复用并持久化）、地址栏/最近访问/显式新建/占位复用（`lastPath` 仅接受固定宿主相对路径，否则回退 `entryPath`）、页内导航、LRU（含调低保留个数立即回收与 `onInstanceEvicted` 回调）、关闭与启动页状态、会话快照持久化与恢复为 `notOpen`、设置默认值与 1~6 夹取及存储注入。代码评审后修正：设置加载夹取写回、观察者多播、相对路径校验、统一 MRU 比较。`swift test` 103 项全过（新增 35 项）。
