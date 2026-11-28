# B25 轮计划书 · 三处定点修复（新增任务行垂直同位 + 任务名光学对齐 + 边界可拖改期）

> 真源优先级（AGENTS.md §6）：**用户当轮决定 > 派工书 > 计划正文 > handoff > README**。
> 证据优先级：实测 > 运行时产物 > 源码 > 文档转述。
> 本文件由控制器（root）维护。控制器**只写** `docs/**`、`reports/**`、`AGENTS.md`；
> `apps/**` 与 `packages/**` 的一切改动**一律派 worker**（AGENTS.md R1 + R8）。

---

## §0 本轮定位（不是重做 B24）

B24（台账 `docs/handoff-ledger-b9-w4.md` §11.36）已把六条 + 第 7 条落盘、门禁 1183 绿、
出正式版 `release\actlog-Setup-1.0.0.exe`（22,899,136 B / sha16 `6DA19AB25A66EE8B`）并装机回读
（`PAYLOAD_MATCH=True` / `DB_UNCHANGED=True`）。

用户当轮在**装机件**上逐条复核，给出三条结论：

1. ① ② ③ ⑤ ⑥ **未再提出异议** ⇒ 视为用户肉眼验收通过（依据 = 用户当轮反馈原文逐条对照；
   本台账**不**据此新增任何视觉判据，只记「用户当轮未再提出异议」这一事实）；
2. ④ **附注了新缺陷**、⑦ **重申仍未齐平**，并**新增一条**「日志主页面任务框左右边界拖不动」。

⇒ 本轮**不是重做 B24**，而是三处定点修复：

| 编号 | 用户当轮原话要点 | 根因（本轮控制器实测坐实） | 归属棒 |
|---|---|---|---|
| **F1**（④ 附注） | 「任务名称填入框和起止日期框，垂直位置错位，需要调整到垂直同样位置」 | `projects_page.dart:1114-1192`：标题框 = `SizedBox(height: fieldHeight)` + `TextField(textAlignVertical: center)` + `_fieldDecoration`（`:1258-1266`，`isDense` + **contentPadding 垂直 10** + Outline 边框）⇒ 输入文字的内容区与日期按钮的内容盒**不同高、不同基准**；按钮文本在按钮内容盒居中 ⇒ 两处文字不在同一垂直位置 | W1 |
| **F2**（⑦） | 「任务名与圆圈视觉还不齐平，位置偏低，请再次调整」 | B24 契约只保证**盒**中心差 ≤1px（实测 0.0px，`b24_day_grid_label_center_test.dart`）⇒ 差的是**字形光学重心**（`○` = JetBrains Mono U+25CB，任务名 = CJK 字体）⇒ **盒中心判据在原理上就看不见这个偏差**（Ahem/盒口径都是对称的） | W2 |
| **F3**（新增） | 「任务框左右边界仍然无法拖动修改任务起止时间（后边界，应该可以拖动到之后的小时段，当前上下边界可以拖动）」 | **本 UI 横轴 = 15 分钟一列**（`slot_layout.dart`：`col = offsetStart ~/ kSlotMinutes`，列宽 = `gridWidth / kGridCols`，见 `titleLimitOf` 同源口径；计划 `docs/superpowers/plans/2026-11-12-b2-grid-timeline.md:104-107`「横轴：15 分钟一格」）⇒ **首段左缘 = 起点、末段右缘 = 终点**，用户说的「左右边界」= 起止时间边界，**与 UI 几何一致，不是口误**。现有实现只有**上下**把手（`day_grid.dart:672-687`，`onVerticalDrag`）⇒ **B24 的 D3「左右按口误处理」裁决在本轮被用户当轮决定推翻** | W2 |

---

## §1 控制器裁决 D8–D12

### D8 —— F2：判据从「盒中心」升级为「**墨迹中心**」
- **裁决**：目标 = **任务名墨迹中心 y == 圆圈字形墨迹中心 y**（容差 ≤1px）；方向按用户原话
  「位置偏低」⇒ **任务名上移**（负偏移）。
- **理由**：B24 的盒中心等式（差 0.0px）在**原理上**无法反映字形光学重心；用户肉眼是唯一的
  正确裁判 ⇒ 判据必须换成与肉眼同一层的量（**墨迹**）。
- **可行性（本轮控制器已核实）**：仓库**随包**有真实字体
  `apps/desktop/assets/fonts/JetBrainsMono-400.ttf`（`○` 用的 `AppFonts.mono`）、
  `NotoSansSC-Regular.ttf`（中文任务名）、`Inter-400.ttf` ⇒ 测试里可用 `FontLoader` 加载真实字形，
  用 `RenderRepaintBoundary.toImage()` 取像素算**墨迹 bbox**（非背景像素判据）⇒ 机器可判定。
- **约束**：偏移必须落成**命名常量**（可复算、可回归），不许散落魔法数。

### D9 —— F3：新增**左右边界把手**，15 分钟吸附
- **裁决**：
  1. **起点把手**挂**首段**（`!seg.continuesAbove`）的**左缘**；
  2. **终点把手**挂**末段**（`!seg.continuesBelow`）的**右缘**（与既有 2px「收尾」深色标记**同位**
     —— 用户抓的就是他看得见的那个标记）；
  3. 拖动映射：**一列 = 15 分钟**（`cellWidth = gridWidth / kGridCols`，与 `slot_layout.dart`
     `titleLimitOf` 同源口径）⇒ `deltaSlots = (累计 dx / cellWidth).round()`，
     `newMinute = align15(old ± deltaSlots * kSlotMinutes)`；
  4. **方向**：**向右拖 = 更晚**（用户原话「拖动到之后的小时段」）；
  5. 夹取：起点 `[0, end - kSlotMinutes]`，终点 `[start + kSlotMinutes, 1440]`；
  6. 落库：一次拖动**只写一次** `reschedule`（沿用 `_endResize` 通道）。
- **保留**：既有**上下**把手与其行为**全部保留**（用户当轮确认「当前上下边界可以拖动」）。
- **B24 D3 作废**：用户当轮决定优先于计划正文（AGENTS.md §6）。

### D10 —— F3：把手的可发现性与不误伤
- **裁决**：命中带宽度 **≥10px**（跨边界内外各 ≥5px），`cursor = resizeLeftRight`；
  可见性 = 默认低对比可见 + 悬停/选中加强；把手**不得吞掉**芯片的点击（点芯片仍要能选中/进详情）。

### D11 —— F1：框与文字**同时**同位
- **裁决**：① 标题框与日期框的**外框**（top / center / bottom）差 ≤0.5px；
  ② 两处**文字墨迹中心**差 ≤1px。不得改动既有交互（700ms 防抖自动提交、回车提交、
  区间选定提交、无「添加任务」按钮、`fieldHeight` 行高口径、既有 l10n 文案）。

### D12 —— 收尾清理（控制器执行，守 R4）
- **裁决**：`release\_staging\`（3 个 payload 备料间）与 `release\_superseded_b23\`（2 个旧包）
  **不删**（R4：历史安装包 payload 一律不删；本机删除被策略拦）⇒ **改名挪出 `release\`**，
  使 `release\` 顶层只剩唯一可分发 exe。挪动前记录每个文件的字节数与 sha16。

---

## §2 写集分配（两棒互斥，可并行）

| 棒 | 写集（可写） | 禁写 |
|---|---|---|
| **W1** 项目页新增任务行 | `apps/desktop/lib/src/pages/projects_page.dart`、`apps/desktop/test/b25_projects_task_row_vertical_test.dart` | `day_grid.dart`、`slot_layout.dart`、`gantt_chart.dart`、`todo_rail_panel.dart`、`l10n/**`、`packages/**`、`docs/**`、`reports/**` |
| **W2** 主页面芯片（光学对齐 + 边界把手） | `apps/desktop/lib/src/widgets/timeline/day_grid.dart`、`apps/desktop/test/b25_day_grid_edge_resize_test.dart`、`apps/desktop/test/b25_day_grid_label_optical_test.dart`、**`apps/desktop/test/b24_day_grid_label_center_test.dart`（仅升级判据，见 §5 W2 授权项）** | `projects_page.dart`、`slot_layout.dart`、`ledger_checkbox.dart`、`gantt_chart.dart`、`l10n/**`、`packages/**`、`docs/**`、`reports/**` |

> `slot_layout.dart` **本轮零改动**（列宽口径由 `gridWidth / kGridCols` 在 `day_grid.dart` 内自取，
> 与 `titleLimitOf` 同源）；若 worker 认为必须改，**先在报告里说明并停下**，由控制器改派。
> 两棒写集互不重叠 ⇒ 可并发；但**同包并发 `flutter test` 会互杀**（历史 OS Error 183）⇒
> **两棒只跑各自的新测试文件，全量由控制器在门禁里统一跑**（或走 `reports\b24-run.ps1` 排他锁）。

---

## §3 全棒通用约束（契约条款，缺一不可）

1. 仓库根 `F:\soft\00selfmade\practilog`；Dart 应用包 `apps/desktop`。
2. **只改 §2 表里列出的文件**。发现别处有问题，**写进报告，不要顺手改**。
3. **零 git 写操作**：不 `git add` / `git commit` / `git push` / 不动分支。
4. Dart 源码：**LF 换行、无 BOM、禁止 `print(`**。
5. **不新增 l10n 键** ⇒ 不动 `l10n_keys.dart`、`l10n/parts/**`、`l10n_harness.dart`、`l10n_base_test.dart`。
6. 新增测试文件名必须以 **`b25_`** 开头（控制器要登记进 `reports\task51-gate.ps1` 的 `$patterns`）。
7. `flutter analyze` 必须**逐字** `No issues found!`；`flutter test` 自己的新测试文件必须全绿。
8. 跑测试前**必须**先把 `apps\desktop\build\test_cache\build` **改名挪走**（不删，R4），
   否则 OS Error 183 挂死。
9. **不跑全量 `flutter test`**（控制器统一跑）；只跑：`flutter test test\b25_<你的文件>.dart`。
10. **模型不可读图**（`read` PNG 直接拒绝）⇒ 观感由用户肉眼验收；你只保证**数值可判定**。
    像素判据用**代码**算（`toImage` + 扫描像素），不是用眼睛看图。
11. 交付回报格式（缺项视为未交付）：
    ① 改动清单（`file:line` + 语义）② 新增测试文件与用例名 ③ 你跑的 `flutter test` 末 10 行**原文**
    ④ `flutter analyze` 末行原文 ⑤ 是否触碰既有测试文件（应为「否」，W2 有一项**已授权**，须逐条说明）
    ⑥ 未决问题 / 风险。

---

## §4 派工书 W1 —— 新增任务行：标题框与起止日期框垂直同位（F1 / D11）

**现状定位（控制器已核对，勿凭记忆）**
- `projects_page.dart:1114-1192`：外层 `LayoutBuilder` → `Column` → `Row(crossAxisAlignment: center)`；
  子项 = `Expanded(SizedBox(height: fieldHeight) → TextField(controller: _title, style: fontSize 13 /
  height: 1, textAlignVertical: TextAlignVertical.center, decoration: _fieldDecoration(...)))`
  + `SizedBox(width: 8)` + `OutlinedButton(key: 'project-task-range-picker', minimumSize/maximumSize
  高度 = fieldHeight, padding: 水平 10, alignment: Alignment.centerLeft) → Text(rangeLabel, fontSize 12)`。
- `fieldHeight = MediaQuery.textScalerOf(context).scale(13) + 24`。
- `_fieldDecoration`（`:1258-1266`）：`isDense: true` + `contentPadding: EdgeInsets.symmetric(horizontal: 10,
  vertical: 10)` + `OutlineInputBorder(radius 6)`。
- **错位机理**：输入文字按 `textAlignVertical: center` 在「边框 + contentPadding」切出的**内容区**里居中，
  而按钮文字在按钮**内容盒**居中；两者内容区**不同高、不同基准** ⇒ 两处文字不在同一水平线。
  外框高度可能相同（都是 `fieldHeight`），但**框与框**与**字与字**都要单独验。

**要求**
1. 标题框与日期框的**外框**同位：`top` / `center.dy` / `bottom` 三者差 **≤0.5px**。
2. 两处**文字墨迹中心 y** 差 **≤1px**。
3. **不得改动既有交互**：700ms 防抖自动提交（D2）、回车提交、区间选定回调提交、无「添加任务」按钮、
   `fieldHeight` 行高口径、既有 l10n 文案与 key。
4. 允许的改法（不限于）：把按钮包进 `SizedBox(height: fieldHeight)`；把输入框 contentPadding 调成
   上下对称且与按钮内容盒一致；必要时用**命名常量**做常量微调（必须注释依据）。
5. 不得改 `_fieldDecoration` 的**其它调用点**的行为（该函数可能被多处复用 —— 先查清调用点，
   若改动会影响其它页面，**改用只在本行生效的方式**，别动共用函数）。

**验收判据（必须可机器判定，禁 `warnIfMissed:false`）** —— 新建
`apps/desktop/test/b25_projects_task_row_vertical_test.dart`
1. 标题框与日期框 `getRect`：`top` 差 ≤0.5px、`center.dy` 差 ≤0.5px、`bottom` 差 ≤0.5px。
2. 两处文字**墨迹中心**差 ≤1px：允许 `FontLoader` 加载随包真实字体 + `RepaintBoundary.toImage()`
   像素扫描算墨迹 bbox；若该手段在测试环境不可用（须在报告里给出**失败证据**），
   退化为**行盒/内容盒中心**判据，但**判据 1 必须仍然成立**。
3. 坏样本自证：把第 4 条里的常量微调去掉 / 把 contentPadding 改回原值 ⇒ **必须判红**。
4. 既有 B24 自动提交用例（`b24_projects_task_autosubmit_test.dart`）**不得回归**。

---

## §5 派工书 W2 —— 主页面芯片：任务名光学对齐（F2 / D8）+ 左右边界把手（F3 / D9–D10）

### 目标 1 · 任务名与圆圈**墨迹**对齐（D8）

1. 现状：B24 契约 `b24_day_grid_label_center_test.dart` 只保证**盒**中心差 ≤1px（实测 0.0px）；
   `○` 字形来自 `ledger_checkbox.dart:111-120`（`Text('○', fontFamily: AppFonts.mono, fontSize 13,
   height: 1)`，装在 22×22 `Container` 里，`alignment: Alignment.center`）⇒ 盒中心齐 ⇒ **光学重心不齐**。
2. 目标：**任务名墨迹中心 y == 圆圈字形墨迹中心 y**（容差 ≤1px），方向 = 任务名**上移**
   （用户当轮原话「位置偏低」）。
3. 实现：偏移落成**命名常量**（例如 `kChipLabelOpticalOffsetY`），值由**实测**确定（§5 目标 3 的手段），
   并写注释说明依据（哪两个字形、实测多少、为什么取这个值）。
4. **实测手段（必须做）**：`FontLoader` 加载随包真实字体
   （`apps/desktop/assets/fonts/JetBrainsMono-400.ttf` + `NotoSansSC-Regular.ttf` + `Inter-400.ttf`，
   按 `_chipBody` 里任务名与 `○` 实际使用的 `fontFamily` 决定加载哪几个）→
   `RenderRepaintBoundary.toImage()` → 扫描像素算**墨迹 bbox**（判据：非背景像素）→
   比较圆圈字形墨迹中心与任务名墨迹中心。
   **判据必须有鉴别力**：把偏移常量改回 0 ⇒ 断言**必须判红**（报告里给出改前/改后的实测数值）。
5. **授权项**：允许修改 `apps/desktop/test/b24_day_grid_label_center_test.dart`，**仅限**把
   「盒中心 ≤1px」判据**升级**为「墨迹中心 ≤1px」/「偏移常量已被应用」；
   **不得放宽**任何判据；报告里必须逐条说明「改了什么 / 为什么 / 新判据的鉴别力证据」。

### 目标 2 · 左右边界把手（F3 / D9–D10）

1. **几何事实**（控制器已核实，勿凭记忆）：横轴 = **15 分钟一列**
   （`slot_layout.dart`：`col = (offsetStart ~/ kSlotMinutes)`，`titleLimitOf` 里
   `cellWidth = gridWidth / kGridCols`）；首段左缘 = 起点、末段右缘 = 终点；
   既有 2px「收尾」深色标记画在**末段右缘**（`day_grid.dart:752-758` 注释）⇒ 终点把手必须与它**同位**。
2. **把手**：
   - 起点把手：首段（`!seg.continuesAbove`）左缘，key 建议 `day-grid-edge-handle-start-<id>`；
   - 终点把手：末段（`!seg.continuesBelow`）右缘，key 建议 `day-grid-edge-handle-end-<id>`；
   - 命中带 ≥10px（跨边界内外各 ≥5px），`cursor: SystemMouseCursors.resizeLeftRight`。
3. **拖动映射**：用**累计 dx + 固定基准**（与既有 `_beginResize/_updateResize` 同款，避免逐次增量
   反噬导致「拖过去又弹回来」）：
   `deltaSlots = (accumDx / cellWidth).round()`；
   起点 `newStart = align15(oldStart - deltaSlots * kSlotMinutes)`（向左拖 = 更早）；
   终点 `newEnd   = align15(oldEnd   + deltaSlots * kSlotMinutes)`（**向右拖 = 更晚**，
   用户当轮原话「拖动到之后的小时段」）；
   夹取：起点 `[0, end - kSlotMinutes]`，终点 `[start + kSlotMinutes, 1440]`。
4. **落库**：一次拖动**只写一次** `reschedule(planItemId, startMinute, endMinute)`（沿用 `_endResize`）。
5. **保留**：既有**上下**把手与行为**全部不动**（用户当轮确认可拖）；既有交互语义（悬停整行含续段、
   单击选中 / 再单击进详情、点空白取消、续段命中 `task53_continuation_hit_test.dart`）**不得回归**。
6. **把手不得吞掉芯片点击**：点芯片仍能选中 / 进详情（既有续段命中测试必须绿）。
7. 可见性：默认低对比可见 + 悬停/选中加强（用户「抓不到」本身就是缺陷）。

**验收判据（必须可机器判定）** —— 新建两个文件
`apps/desktop/test/b25_day_grid_edge_resize_test.dart` + `apps/desktop/test/b25_day_grid_label_optical_test.dart`
1. 构造一条**跨小时**计划（如 09:00–10:30）⇒ 断言：末段**右缘**存在 `day-grid-edge-handle-end-<id>`，
   且其矩形右缘与末段右缘差 ≤2px；首段**左缘**存在 `day-grid-edge-handle-start-<id>`，
   其矩形左缘与首段左缘差 ≤2px。
2. 拖动终点把手向右 1 列（= 1 × `cellWidth`）⇒ 断言 `endMinute` **+15**（15 分钟吸附），
   且 `reschedule` **被调用 1 次**、参数为新值。
3. 拖动起点把手向左 1 列 ⇒ `startMinute` **−15**；且不得越过 `end - 15`、不得 <0（夹取正确）。
4. 坏样本自证：把映射改成「dx 不按列换算」（例如 1px = 1 分钟）⇒ **必须判红**。
5. 既有 `day_grid` 相关测试**全绿**（`timeline_day_grid_test.dart` /
   `task53_continuation_hit_test.dart` / `b24_day_grid_hover_highlight_test.dart` /
   `b24_day_grid_label_center_test.dart`），**不得**改既有断言来迁就实现（唯一授权项见目标 1 第 5 条）。
6. 光学：断言**墨迹中心**差 ≤1px；坏样本（偏移常量改回 0）**必须判红**。

---

## §6 验收与门禁（控制器亲跑）

1. **写集白名单登记**：控制器把 `apps/desktop/test/b25_*.dart` 与 `docs/b25-plan.md`
   登记进 `reports\task51-gate.ps1` 的 `$patterns`（`reports\` 被 gitignore ⇒ 登记不进版本库，
   属 B19 起既有先例）。
2. **门禁**：`reports\task51-gate.ps1 -ExpectDesktopTests <当轮实测数>`（**等值比较**，禁沿用旧数 1183）。
3. **硬判据**：`flutter analyze` 逐字 `No issues found!`；desktop 全量 == 当轮实测数且 `+0 -0`；
   core_data **204** / core_db **98** / core_domain **91**（本轮 `packages/**` 零改动 ⇒ 不得变）；
   `VIOLATIONS=0`；`OUT_OF_SET=0`；`.ps1` 纯 ASCII + CRLF + 无 BOM；Dart 源 LF、无 BOM、无 `print(`。
4. **出包（R3 严格两步）**：① 在 `apps\desktop` 目录内 `flutter build windows --release`；
   ② `tools\build\make_installer.ps1 -Version '1.0.0'`。`actlog.exe` 恒不变**不得作判据**，
   只认 `data\app.so` 的 sha16。
5. **静默装机回读**：`reports\task103-install-b14.ps1` 装新包（会杀运行实例），
   回读 `D:\Program Files\actlog\data\app.so` 的 sha16 必须与构建树一致；`userdata\actlog.db`
   装配前后全等（`DB_UNCHANGED=True`）。装完**重新拉起**装机件供用户肉眼验收。
6. **台账**：追加 `docs\handoff-ledger-b9-w4.md` §11.37（纯 CRLF、锚点唯一、末尾非空行 + 断言在末尾、
   改前改后 sha16 核对），并更新 `AGENTS.md` §7 状态快照与 §2 R3 分发禁令真源行。
7. **清理（D12）**：把 `release\_staging\` 与 `release\_superseded_b23\` **改名挪出 `release\`**，
   挪动前记录每个文件字节数与 sha16；**不删**（R4）。

---

## §7 本轮挂账

| # | 挂账 | 状态 |
|---|---|---|
| 1 | F1 / F2 / F3 三处修复的**界面观感** | **B25 未闭合**（新包装好后交用户肉眼验收） |
| 2 | ① ② ③ ⑤ ⑥ 用户肉眼验收 | **B25 视为通过**（用户当轮未再提出异议，依据=反馈原文） |
| 3 | `apps\desktop\build\test_cache\` 下约 300 个 `build_moved_*` / `build_stale_*` 历史目录 | 沿用（B24 挂账第 2 项，R4 只改名不删） |
| 4 | W1/W2 遗留日志文件（若落在 `reports\`） | 沿用 B24 先例（白名单内可留） |
| 5 | git commit / push | 本轮零 git 写操作、未获授权 |

---

## §8 控制器记录

- **B25 开工**：完成三份真源通读（`AGENTS.md` 全文 + `handoff-ledger-b9-w4.md` §11.36 +
  `b24-projects-timeline-plan.md` 全文）+ 本文件落盘。
- **本轮根因实测**（控制器亲读源码坐实，非转述）：
  ① `projects_page.dart:1258-1266` 的 `contentPadding` 垂直 10 + `isDense` ⇒ 输入文字内容区
  与按钮内容盒不同基准；② B24 盒中心等式（0.0px）**原理上**看不见字形光学重心；
  ③ `slot_layout.dart` 的 `col = offsetStart ~/ kSlotMinutes` + `cellWidth = gridWidth / kGridCols`
  ⇒ **横轴 = 15 分钟一列**，用户「左右边界 = 起止时间边界」**与几何一致**（B24 D3 裁决作废）。
- **随包真实字体存在**（`apps/desktop/assets/fonts/`：JetBrainsMono-400/500、Inter-400/500/600、
  Fraunces-400/600/700、NotoSansSC-Regular、NotoSerifSC-Regular + licenses）⇒ 墨迹级判据可行。
- **零 git 写操作**（沿用 B23 / B24 纪律）。
