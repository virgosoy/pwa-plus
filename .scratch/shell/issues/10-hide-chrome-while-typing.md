# 10: 输入时隐藏上下固定栏

**What to build:** 当用户在子应用（壳内的网页）里输入、键盘弹出且地址栏未聚焦时，隐藏顶部栏（地址栏 + 最近访问 + 错误提示）和底部导航栏，把空间还给页面；键盘收起、或焦点回到地址栏时恢复。地址栏提交成功后主动收起键盘。

**Blocked by:** None

**Status:** ready-for-agent

- [ ] 键盘弹出且地址栏未聚焦时，顶部栏和底部导航栏隐藏（0.2s `easeInOut` 动画）
- [ ] 键盘收起、或地址栏获得焦点时恢复
- [ ] 在网页上向下滑动可以收起键盘（`scrollView.keyboardDismissMode = .interactive`）
- [ ] 地址栏点「打开」/回车成功后键盘收起
- [ ] 硬件键盘（键盘 frame 高度为 0）不触发隐藏
- [ ] 真机验收；不改 `ShellCore`、不加单测

## Comments

- 2026-12-10：由 `/grilling` 定案：
  - 隐藏范围 = 顶部整条 + 底部导航；输入期间不能直接点地址栏，需先收起键盘。
  - 检测 = 键盘通知（要求 frame 高度 > 0）+ 地址栏 `@FocusState`；不做 JS 注入，不做 Safari 式随滚动收起。
  - 收起键盘 = `keyboardDismissMode = .interactive`（下滑），不加额外工具条/悬浮按钮。
  - 动画 = 0.2s `easeInOut`。
  - 「输入时仍能切子应用」的后续想法记录在 `draft.md` §G，不在本工单范围。
