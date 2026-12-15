# 10: 真机 QA 与文档同步

**What to build:** 执行真机验收并同步相关文档；记录风险验证结果。

**Blocked by:** 01, 02, 03, 04, 05, 06, 07, 08, 09

**Status:** ready-for-agent

- [ ] 真机 QA 脚本（更新 `docs/setup/device-smoke-test.md` 或新增文档）：多实例保活无重载、切换器预览、已回收占位、关闭 / 启动页、同路径新建与 `#序号`、地址栏选择面板、最近访问点按 / 长按、「上一个 app」往返、键盘上方入口、三个设置项生效（含保留个数调到 1 触发回收）、重启恢复未打开占位（截图存盘开 / 关）、滚动与焦点恢复、多 WebView 内存观察
- [ ] 验证并记录：保留个数默认 4 的内存表现；隐藏 / 显示后滚动是否稳定；JS 焦点恢复是否稳定
- [ ] 更新 `docs/shell-restrictions.md`（导航 / 多实例 / 切换器 / 存储清理口径）
- [ ] 更新 `docs/sub-app-development.md`（多实例保活、页内导航不新开、重启未打开、截图与设置影响）
- [ ] 更新 `draft.md` §G 与 `.scratch/shell/spec.md` 相关描述或加链接
- [ ] 核对 `GLOSSARY.md` 术语与实现一致
- [ ] 验收中发现偏差记入对应工单 Comments 或新建工单

## Comments

- 2026-12-14：由 `/mattpocock-skills:grilling` 定案。见 `.scratch/app-switcher/spec.md` 与 ADR-0005。
