# 11: 切换器 2 列网格（快速切换）

**What to build:** 把整屏切换器从横向整屏卡片轮播改为 2 列竖向卡片网格：一屏可见 4 张卡片、点按即切，去除上滑关闭。

**Blocked by:** 05

**Status:** ready-for-agent

- [x] 卡片改为 2 列竖向网格（竖向 `ScrollView` + `LazyVGrid`），行/列间距 12pt、页面左右边距 16pt；4 张卡片在 iPhone 14 上一屏完整可见
- [x] 卡片预览区固定 2:3（宽:高），截图 `scaledToFill` 顶部对齐裁切填满；名称/状态放预览下方独立信息栏，文字占位居中
- [x] 当前卡片保留在 MRU 第一位并高亮；占位（已回收 / 未打开）与运行中卡片混排；`#序号` 徽标与变灰不变
- [x] 移除上滑关闭手势，仅保留右上角 × 与 VoiceOver「关闭」动作
- [x] 不改 `ShellCore`（`SwitcherPresentation` / 排序 / 状态文案 / 空状态 / 底栏与键盘上方入口 /「上一个 app」不变）
- [ ] 手动 UI 验收（`docs/setup/app-switcher-qa.md` §2 第 3 步、§3 第 2 步）：2×2 一屏可见、顶部对齐裁切、× 关闭、上滑不关闭

## Comments

- 2026-12-21：由 `/mattpocock-skills:grilling` 定案。目标：解决切换器一屏只显示一张卡片、滚动麻烦的问题。决策：2 列竖向网格；预览区 2:3 顶部对齐裁切 + 独立信息栏；占位与运行中卡片混排；当前卡片保留高亮；移除上滑关闭（与竖向滚动冲突）；不加页面内新入口/手势；不新增 `ShellCore` 逻辑。
- 2026-12-21：已实现。`ios/App/SwitcherView.swift`：`cardList` 改为竖向 `ScrollView` + 2 列 `LazyVGrid`（间距 12pt、横向边距 16pt）；`SwitcherCardView` 移除上滑关闭手势，预览区用 `Color.aspectRatio(2/3, .fit)` + `.overlay(alignment: .top)` 内 `Image.scaledToFill()` + `.clipped()` 实现顶部对齐裁切填充，信息栏适配半屏宽（名称 `subheadline.semibold` 单行、状态 `footnote` 最多两行）。同步更新 `.scratch/app-switcher/spec.md`（关闭卡片与切换器 UI 段）、`docs/shell-restrictions.md` §1.6、`docs/setup/app-switcher-qa.md` §2/§3。验证：`ios/ShellCore` 全量 136 项测试通过；`swift -frontend -parse ios/App/SwitcherView.swift` 语法检查通过（Windows 无 iOS SDK，未编译/类型检查）；`node scripts/check-doc-paths.mjs` 通过。真机 UI 验收待执行。
- 2026-12-22：代码评审修订：`cardList` 改名 `cardGrid`；`previewArea` 改用 `shownImage` 统一判断有图与变灰遮罩（去掉重复判断）；无截图占位字体随半屏卡片缩小（图标 `title2`、名称 `subheadline.semibold`）；本工单「缩略图」改为术语表用词「卡片」；spec 措辞「无需横向滚动」改为「无需滚动」。
