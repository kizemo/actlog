# B26 · 时间轴自由分钟拖拽 + 标题就地编辑

> 控制器会话：`mvs_47830ef1fcd54b718db8bcecade6eb67`
> 前序批次：B25（`docs/b25-plan.md`，台账 §11.37）
> 本文件是 B26 的唯一派工真源；实现由 worker 子会话执行，控制器只写本文件与台账。

---

## 1. 背景与用户诉求（原话拆条）

用户在 B25 装机件上肉眼验收后提出三条，前两条属同一处交互，第三条独立：

| 编号 | 用户原话 | 诉求本质 |
|---|---|---|
| D1 | 「计划任务未必开始和终止时间，卡在 00/15/30/45 这些分钟点，在表格中，未必占据整个单元格。因此，通过拖拉调整起始时间，不能限制在这些分钟位置」 | 拖拽落点必须是**任意分钟**，不得吸附到 15 分钟刻度；任务框几何按分钟渲染，允许不占满整格 |
| D2 | 「鼠标长按可以拖动起始或终止时间点到上或下一行（多行），跨越当前小时行」 | 长按任务框边缘即可拖动起止点，可**跨多行、跨小时行**连续拖动 |
| D3 | 「项目页，项目标题、任务标题，点击后仍然无法直接编辑，没达到要求」 | 项目卡片标题与任务行标题**点击即变输入框**，回车/失焦提交并落库 |

---

## 2. 根因（控制器只读勘察结论，已回读源码确认）

### 2.1 D1/D2 的主因不是「吸附函数写错了」，而是「长按拖动根本没走到边界调整这条路」

1. `apps/desktop/lib/src/widgets/timeline/day_grid.dart:724` —— 上下两个把手只在 `if (selected)` 时挂载。
   用户长按拖动时任务通常**未选中**，于是命中的是首段的 `Draggable`（同文件 `:677`），
   走的是「整条任务搬到另一格」，落点由 `DragTarget.onAcceptWithDetails` → `minuteOfSlot(row, col)`
   （`slot_state.dart:166`）计算，**返回值必然是该格格首 = 15 的倍数**。这就是「卡在 00/15/30/45」的第一现场。
2. `day_grid.dart:1352` / `:1361` —— 即便抓到了把手，`_updateResize` 仍用
   `alignMinuteDown(raw)` / `alignMinuteUp(raw)`（`slot_state.dart:188/194`，按 `kSlotMinutes = 15` 取整）。
   第二现场。
3. `day_grid.dart:1593` —— 横向边界拖动 `final int slots = (accum / _resizeCellWidth).round();`
   再 `slots * kSlotMinutes`，整列 15 分钟步进。第三现场。
4. `day_grid.dart:1431-1433` —— 横向拖动预览矩形按 `~/ kSlotMinutes` 反算列号，几何也被量化成整列。
5. `day_grid.dart:729/736` —— 把手命中带高 6px、视觉线 2px，长按极易失手。
6. `day_grid.dart:1356` / `1366` —— 预览夹取下界写死 `0`，但 `layout.minuteAt` 内部经
   `DayWindow.clampMinute`（`slot_state.dart:106`）已把值夹进 `[startMinute, endMinute-15]`，
   即默认窗口 06:00–23:45：**跨到 06:00 以上一行的拖动被这一层悄悄吃掉**，与 D2「跨越当前小时行」直接冲突。

### 2.2 D3 的主因是「根本没有重命名通道」

- `apps/desktop/lib/src/pages/projects_page.dart:645` —— 项目标题是裸 `Text(project.name)`，无手势。
- `projects_page.dart:866` —— 任务标题是裸 `Text(milestone.title)`，其外层 `GestureDetector.onTap = onSelect`
  （`:818`）只做选中。
- `apps/desktop/lib/src/data/project_store.dart` 公开方法清单里**没有** `renameProject` / `renameMilestone`
  （只有 `createProject` / `createMilestone` / `setMilestoneTargetDate` / `setMilestoneRange` /
  `setMilestoneAchieved` / `setProjectDomain` / `scheduleToDay` …）。
  所以「点了没反应」不是交互没接上，是**下游没有落库入口**。

---

## 3. 交付契约（行为判据，worker 必须逐条满足）

### 3.1 自由分钟拖拽（D1）

- C1 纵向拖上边界：落点 = 指针所在分钟，**精确到 1 分钟**；不再出现「只能落到 15 的倍数」。
- C2 纵向拖下边界：同上。
- C3 横向拖左/右边界：位移按「像素 ÷ 列宽 × 15 分钟」四舍五入到分钟，**最小步进 1 分钟**；
  原来「1.4 个列宽只走 1 列 = 15 分钟」的量化必须消失。
- C4 预览矩形（`_segmentRectFor`）与落库值必须**同源**：看到哪条边，落库就是哪条边。禁止预览按分钟、落库按整列。
- C5 任务框几何按分钟渲染：`06:07–07:23` 这类起止必须画成 76 分钟高（不是 90 分钟），横向同理。
- C6 最小持续时长 1 分钟；`start < end` 恒成立；`0 ≤ minute ≤ 1440`。
- C7 值未变（位移 < 半分钟）时**零写库**（沿用 B25 F3 的「只写一次 oplog」纪律）。

### 3.2 长按跨行拖动（D2）

- C8 长按任务框**上缘或下缘热区**（建议 ≥ 14px，视觉线仍 2px）即进入边界调整；
  **不要求先选中**（悬停或按下即可）。落地方式由 worker 选（`onLongPressStart/MoveUpdate/End`
  或扩大命中区的 `onVerticalDrag*`，或两者并存但互斥），只认行为。
- C9 拖动中可连续跨越任意多个整点行（含从 06:xx 向上跨到 05:xx 以外的方向）——
  **不得**在 `DayWindow.clampMinute` 那一层被静默夹死。若数据模型限定 0–1440，则夹到 0–1440，
  但必须是**整日范围**而不是网格窗口范围。
- C10 把手在拖动全程保持挂载（B25 已踩过：把手被移出树 → `onVerticalDragEnd` 不触发 → 写入丢失）。
- C11 长按边界不得同时触发整条 `Draggable` 搬运（两者互斥，同一次按下只能有一个结果）。

### 3.3 标题就地编辑（D3）

- C12 单击项目卡片标题 → 原地变 `TextField`（带稳定 `ValueKey`），文字全选、聚焦。
- C13 单击任务行标题 → 同上。单击标题**不得**顺带触发「选中项目/任务」以外的副作用。
- C14 提交：回车或失焦 → 调 `renameProject` / `renameMilestone` 落库（oplog 一条、`rev+1`）。
  值未变 → 零写库。
- C15 取消：Esc → 回退旧值、零写库。
- C16 空标题 / 全空白：不落库，任务行复用既有 `projectsTaskTitleRequired`；项目标题同理回退旧值。
- C17 落库失败：界面回退旧值并给出可见提示，不留半截状态。

### 3.4 落库通道（新增，最小面）

- `project_store.dart` 增 `Future<void> renameProject({required String projectId, required String name})`
  与 `Future<void> renameMilestone({required String milestoneId, required String title})`。
  写法照抄同文件 `setMilestoneRange`（`:595`）：`writeWithOplog` + `PlanItemCompanion` 同款
  `Value(...)` + `updatedAt` + `originDeviceId` + `rev: row.rev + 1`。
- 里程碑改名后，若该里程碑已 `scheduleToDay` 生成过关联 todo，标题需同步（复用 `_updateTodo` /
  `_reconcileTodo`），否则今天页会出现旧名。
- 校验复用 `ProjectValidationError`，不新增错误枚举（除非确无可用项，须在汇报里写明理由）。

---

## 4. 写集表（worker 独占；控制器不得触碰）

| 文件 | 动作 | 说明 |
|---|---|---|
| `apps/desktop/lib/src/widgets/timeline/slot_state.dart` | 改 | 新增分钟精度换算纯函数；`alignMinuteDown/Up` **保留原义**（`slot_range_dialog.dart` 与既有测试仍依赖 15 分钟语义），新增函数不得改它们的返回值 |
| `apps/desktop/lib/src/widgets/timeline/day_grid.dart` | 改 | 把手命中区/挂载条件/长按、纵向与横向分钟精度、预览矩形分钟化、整条拖放落点分钟化 |
| `apps/desktop/lib/src/pages/projects_page.dart` | 改 | 项目标题、任务标题就地编辑 |
| `apps/desktop/lib/src/data/project_store.dart` | 改 | `renameProject` / `renameMilestone` |
| `packages/core_db/**` | **禁止** | 门禁 `$pkgAllowed` 白名单之外任何 `packages/` 路径都会算 `VIOLATIONS`。重命名只用 `project_store.dart` 既有 drift companion（`ProjectCompanion(name:)` / `MilestoneCompanion(title:)`）+ `writeWithOplog`，**不需要**动 core_db；若实现时发现非动不可，**停下来汇报**，由控制器决定是否开白名单 |
| `apps/desktop/test/b26_*.dart` | 新增 | 见 §5 |
| `apps/desktop/test/**`（既有） | 仅必要时改 | 只允许改「断言 15 分钟吸附」这一类被本轮**有意改变**的既有行为，逐条在汇报里点名 |

**控制器独占**：`docs/b26-plan.md`、`docs/handoff-ledger-b9-w4.md`、`reports/task51-gate.ps1`（白名单登记）、
`reports/b26-*.ps1`、`docs/B1_验收记录.md`。

---

## 5. 验收判据（新测试，必须有鉴别力）

新增 `apps/desktop/test/b26_day_grid_free_minute_test.dart` 与
`apps/desktop/test/b26_inline_title_edit_test.dart`，至少覆盖：

好样本（期望生效）
1. 拖下边界到 07:07 → `reschedule(endMinute: 427)`，且只写一次。
2. 拖上边界到 06:53 → `reschedule(startMinute: 413)`。
3. 上边界从 07:10 连续向上拖 3 行到 04:40 → 预览/落库 `startMinute = 280`，全程无中断。
4. 右边界拖 1.4 列宽 → `endMinute = 原值 + 21`（不是 +15）。
5. 整条长按拖到下一行 + 指针偏移 7 分钟 → 落点分钟 = 指针分钟（非格首）。
6. `06:07–07:23` 的条目渲染高度 = 76 分钟对应像素（不是 90）。
7. 项目标题点击 → 出现输入框；输入「新名字」+ 回车 → `renameProject` 调 1 次、oplog 1 条。
8. 任务标题同上 → `renameMilestone` 调 1 次。
9. 里程碑改名后关联 todo 标题同步。

坏样本（期望不生效，防假绿）
10. 拖动位移 < 半分钟 → 值不变、零写库。
11. 上边界拖过头到 `end` 之后 → 夹到 `end - 1`，`start < end` 仍成立。
12. 空标题回车 → 不落库、提示可见、旧标题仍在屏上。
13. Esc → 回退旧值、零写库。
14. 落库抛错 → 界面回退旧值 + 错误提示可见。

门禁期望：`analyze` 逐字 `No issues found!`；桌面 `flutter test` = **1196 + 新增用例数**；
四包 analyze 逐字；`VIOLATIONS=0` / `OUT_OF_SET=0`。

---

## 6. 执行顺序（铁律）

1. worker 改码 + 补测试，**本地只跑定向用例**（`flutter test test/b26_*.dart --concurrency 4`）。
2. worker 交回写集与自测数字；控制器跑全量门禁（跑前先把
   `apps\desktop\build\test_cache\build` 改名挪走，否则 OS Error 183 挂死）。
3. 门禁绿 → 两步出包（`flutter build windows --release` → `tools\build\make_installer.ps1 -Version '1.0.0'`）。
4. 装机回读（`reports\task103-install-b14.ps1`，看 `PAYLOAD_MATCH` / `DB_UNCHANGED`）。
5. 台账追加 §11.38，挂账「用户肉眼验收」。

镜像必须**进程内**设置：
```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
```

---

## 7. 风险与回滚

| 风险 | 缓解 |
|---|---|
| 改分钟精度导致既有 15 分钟断言批量判红 | `alignMinuteDown/Up` 保留原义，只在新路径用新函数；既有测试若要改，逐条点名并在台账写明「有意变更」 |
| 长按与整条 `Draggable` 抢手势 | 同一次按下只允许一个胜者；测试必须覆盖「长按边界不会搬走整条」 |
| 把手挂载条件放宽后与复选框/双击详情抢点击 | 热区只贴上下缘 ≥14px，且只在外壳内；双击行为保持 |
| 标题就地编辑与行选中互相吞事件 | 标题用独立 `GestureDetector` 包住，`onTap` 只进编辑态；行的其余区域行为不变 |
| 里程碑改名后 todo 标题不同步 | 显式测试第 9 条 |

回滚：写集全部在 `apps/desktop/lib` + 可选 `packages/core_db`，`git checkout --` 即可；本轮不删文件、不加迁移。