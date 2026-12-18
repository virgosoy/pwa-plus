# 10: 真机 QA 与文档同步

**What to build:** 执行真机验收并同步相关文档；记录风险验证结果。

**Blocked by:** 01, 02, 03, 04, 05, 06, 07, 08, 09

**Status:** ready-for-human

- [x] 真机 QA 脚本（更新 `docs/setup/device-smoke-test.md` 或新增文档）：多实例保活无重载、切换器预览、已回收占位、关闭 / 启动页、同路径新建与 `#序号`、地址栏选择面板、最近访问点按 / 长按、「上一个 app」往返、键盘上方入口、三个设置项生效（含保留个数调到 1 触发回收）、重启恢复未打开占位（截图存盘开 / 关）、滚动与焦点恢复、多 WebView 内存观察
- [ ] 验证并记录：保留个数默认 4 的内存表现；隐藏 / 显示后滚动是否稳定；JS 焦点恢复是否稳定
- [x] 更新 `docs/shell-restrictions.md`（导航 / 多实例 / 切换器 / 存储清理口径）
- [x] 更新 `docs/sub-app-development.md`（多实例保活、页内导航不新开、重启未打开、截图与设置影响）
- [x] 更新 `draft.md` §G 与 `.scratch/shell/spec.md` 相关描述或加链接
- [x] 核对 `GLOSSARY.md` 术语与实现一致
- [ ] 验收中发现偏差记入对应工单 Comments 或新建工单

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
- 2026-12-18：文档与真机验收脚本已同步（Windows 环境无 iOS SDK/真机，真机验收项待设备主人执行）。
  - 新增真机验收脚本 `docs/setup/app-switcher-qa.md`（覆盖清单全部场景、结果记录表与三项风险验证记录），并在 `docs/setup/device-smoke-test.md` 顶部加链接；新增验收页 `web/switcher/index.html`（`/pwa-plus/switcher/`：WebView 加载次数、渲染时间、实时滚动位置、单行/多行输入、同域链接、40 行滚动区），并登记到 `web/index.html` 目录。
  - 更新 `docs/shell-restrictions.md`：1.2 导航（当前实例内导航、底栏按钮、键盘上方入口）、1.3 存储（设置分组、清理不影响壳自身数据、多实例共享网站数据）、1.5 桥（每实例 Coordinator）、新增 1.6 多实例、切换器与设置、§3 表格（重启恢复内存不可行、按实例隔离未做）、§4 改动指引、§5 记录位置。
  - 更新 `docs/sub-app-development.md`：核对日期、§2 关键事实第 7/8 条（多实例、保活/回收/重启占位、共享网站数据、焦点恢复、卡片名称、截图与设置）、§9 当前实现约束、§10 参考文件。
  - 更新 `draft.md` §G（输入时切换已落地、多实例保活与切换器及风险回退方向、页面名称/图标记录）与 `.scratch/shell/spec.md`（Solution、壳 UI 与 Further Notes 加多实例说明与链接）。
  - 核对 `GLOSSARY.md`：「实例」细化为运行中才持有 WebView、同路径多实例以 `#序号` 区分；新增「启动页」；其余术语（运行中/已回收/未打开/切换器/卡片/保留实例个数/切换器截图 等）与实现一致。
  - 发现的偏差（已记入工单 05 Comments）：app-switcher spec 要求 manifest 名称/图标优先，当前实现只取加载完成时的 `document.title`（无标题回退入口相对路径），未解析 manifest 且卡片无页面图标。
  - 剩余真机验收项（含三项风险验证）待 macOS/Xcode/iPhone 环境按 `docs/setup/app-switcher-qa.md` 执行后勾选并回填结果。
