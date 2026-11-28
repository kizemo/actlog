# B28 派工书 · 修「下边界不落到最末小时行」+ 加「左右边界可上下跨小时拖动」

> 本文件是**唯一实现契约**（AGENTS.md R8）。worker 只按本文件干活，不自行扩大范围。
> 控制器（root）**不改** `apps\**` / `packages\**`（R1）。

---

## 0. 背景与用户原话

B27 已出包装机（`release\actlog-Setup-1.0.0.exe` / 22,905,984 B / sha16 `E692D7FAF5DB7400`），
用户装机后肉眼验收，**B27 的纵向改起止能力被认可**，但又报了两条：

**用户原话（B28 的全部需求来源，不得改写）**：

> 通过拖动任务条的上下边界，可以跨小时拖动。但下边界不会扩展到最末小时行，导致无法再拖动下边界把结束时间跨小时减小。
> 拖动右边界向右到小时末尾后，可以自动扩展到下一个小时；拖动左边界向左到小时开始后，可以自动扩展到上一个小时；需要拖动左右边界上下移动就可以把边界跨小时向上或向下移动，不仅仅限于左右移动。
> 请再次进行修改。

拆成三件事：

| 编号 | 诉求 | 性质 |
|---|---|---|
| **B28-1** | 改「结束时间」的**下边界把手必须落在任务的最末小时行**（现在落在**首段**），这样才能直接抓住任务真正的下缘，把结束时间**跨小时减小** | 缺陷 |
| **B28-2** | **左右边界（左右把手）也要能上下拖**，把边界跨小时上移 / 下移（现在只有左右方向） | 新增能力 |
| **B28-3** | B27 已有的能力与 B25/B26 的既有行为**一律不回归** | 硬约束 |

**验收场景（用户会这样试，worker 必须自测同款路径）**

1. 抓**任务条下边界**上下拖 ⇒ 结束时间跨小时增减（能减小、能增大）。
2. 抓**右边界**向右拖到小时末尾 ⇒ 自动扩展到下一个小时（B26 既有，保留）。
3. 抓**左边界**向左拖到小时开始 ⇒ 自动扩展到上一个小时（B26 既有，保留）。
4. 抓**左 / 右边界上下拖** ⇒ 边界跨小时上移 / 下移。

---

## 1. 控制器只读复核的事实（已实测，worker 可在代码里核对行号，不必重证）

### 1.1 坐标系（`slot_layout.dart`）

- **X 轴 = 小时内的分钟**：一行 = 1 小时，行宽 = 网格宽，列宽 = `gridWidth / kGridCols`，一列 = `kSlotMinutes`（15 分钟）。
  段矩形横向换算见 `slot_layout.dart:332`（`tileRect`）与 `day_grid.dart:1490`（`_minuteRectOf`，分钟精度）。
- **Y 轴 = 小时行的堆叠**：`rowTops[row] + lane * kLaneHeight + kLaneContentInset`，段净高恒 `kLaneContentHeight = 18`（`slot_layout.dart:301` / `:319`）。
- `yOfMinute`（`:258`）/ `minuteAt`（`:269`）互逆且跨行连续，**本轮不动它们的数学**。

### 1.2 四个把手的现状（`day_grid.dart`）

| 把手 | 挂载位置 | 拖动能力 | 代码位置 |
|---|---|---|---|
| 左边界（改开始） | **首段**（`!seg.continuesAbove`） | 只有横向 | `_edgeHandlesOf` `:1649` / `_edgeResizeHandle` `:1671` |
| 右边界（改结束） | **末段**（`!seg.continuesBelow`） | 只有横向 | 同上 |
| 上边界（改开始） | **只挂 `seg.isHead`（首段）** | 纵向 | `_verticalHandlesOf` `:1595` |
| 下边界（改结束） | **只挂 `seg.isHead`（首段）** ← **B28-1 的根因** | 纵向 | 同上 |

- 上下把手挂在**网格级** `Stack`，排在左右把手**之后** ⇒ 逆序命中第一层是上下把手（B27 · R1，保留）。
- `_edgeResizeHandle` 的 `GestureDetector` 只有 `onHorizontalDragStart/Update/End`（`:1704`）⇒ **纵向拖动落在整条 `Draggable` 上（换列/换车道），边界不动** ← B28-2 的根因。
- 横向分钟换算：`_beginEdgeResize` `:1738` / `_updateEdgeResize` `:1766`，`delta = minuteDeltaOfDrag(accumDx, cellWidth)`（`slot_state.dart:215`，`dx / cellWidth * 15` 四舍五入到分钟），基准恒为 `entry.startMinute/endMinute`（不反噬预览值）。
- 纵向分钟换算（B27 · R2，**一字不改**）：`_beginResize` `:1377` 记 `_resizeAnchorY`（段的渲染上缘）+ `_resizeBaseMinute`；`_updateResize` `:1403` 算
  `raw = clampToDay(base + (layout.minuteAt(anchorY + accum) − layout.minuteAt(anchorY)))`，`accum == 0` ⇒ `raw == base`（零跳变）。
- 夹取口径：整日 `0..1440` 走 `clampToDay`（`slot_state.dart:207`），最小持续 1 分钟（`end ≥ start + 1`）。

### 1.3 预览的现状与它的后果（B28-1 的第二根因）

- 布局**只在 build 里算一次**：`day_grid.dart:333` `_entries = gridEntriesOf(items, …)` → `:341` `layoutSlots(win, _entries)`。拖动期间布局**不重算**。
- 纵向预览只作用在 **head 段**：`_segmentRectFor` `:1512` 的纵向分支 `:1551` `if (!seg.isHead) return base;`。
- 后果：拖**下边界**时，被拉长的是**首段**（第一个小时行），任务真正的下缘（在**末段 / 最末小时行**）**纹丝不动**；用户看到的与落库的值脱节 ⇒ 这正是「拖不动 / 跨小时减小做不到」的观感来源。

### 1.4 B27 台账已登记、用户本轮**确认**要修的那条

`docs\handoff-ledger-b9-w4.md` §11.39「九、未做项与风险 ①」：长任务的末端把手缺口，判定为架构级改动，**留待用户肉眼验收决定是否开 B28**。
用户本轮已报 ⇒ **B28 就是这一批**，本轮要修掉它。

---

## 2. 修复要求（行为契约；实现细节 worker 自选，但行为必须逐条满足）

### B28-1 · 上下把手按**端点**归属，下边界落到最末小时行

1. 上把手（改开始）挂**首段**；下把手（改结束）挂**末段**。
   末段判定**必须与 `_edgeHandlesOf` 同源**（`!seg.continuesBelow`），不要另立口径 —— 两条边界必须落在同一条段上，否则右边界和下边界会分家。
2. 锚点 `anchorY` = 被挂那一段在**按下那一帧**的静态 `rect.top`（在段外算好再快照，别在拖动中现算）。
3. 纵向预览必须作用在**被拖的那一段**上（不再只对 head 生效）：改开始 ⇒ 首段；改结束 ⇒ 末段。
4. **预览必须跟随指针**（硬要求，用户肉眼判）：拖下边界时，末段的下缘矩形随指针上/下走；拖上边界时，首段的上缘随指针走。
   **不许**出现「数值变了但边界纹丝不动」的情形（这是 B27 遗留的观感缺陷）。
   - 两条可选实现，worker 自选其一并在报告里说明理由：
     - **(a) 预览期间重算布局**：拖动时把 `_resizingId` 那条的起止换成 `_resizeStartMinute/_resizeEndMinute` 再 `layoutSlots`，让段重新切分、把手跟着新布局走。**若走这条：只对纵向拖动启用**，横向保持 B26 的「行内夹取」口径不变（否则会动 `b26` 既有断言）。
     - **(b) 不重算布局**：被拖的那一段按 `dy` 平移（末段平移 ⇒ 整小时位移时与真值逐像素一致，因为整小时位移不改变「行内分钟」）。改动面小、回归风险低。
   - 无论哪条：**拖动数学所用的行几何必须取按下那一帧的稳定布局**（快照），不得用随预览变化的布局 —— 否则行高一变锚点分钟就漂移。
5. **跨小时可减**：末段下边界**向上**拖过一条行界，结束分钟必须**减少对应小时数**（按行高逐行算，不许写死 44），且不得小于 `start + 1`。

### B28-2 · 左右边界支持纵向拖动（跨小时上移 / 下移）

1. `_edgeResizeHandle` 的 `GestureDetector` 增加纵向拖动分支；**方向仲裁优先用 Flutter 识别器自带行为**
   （`HorizontalDragGestureRecognizer` 只在 `|dx| > |dy|` 且过 slop 时准入，`VerticalDragGestureRecognizer` 反之 ⇒ 横向拖动仍旧走横向、纵向拖动走纵向）。**不要自己写方向仲裁**，避免两套识别器互相抢。
2. 纵向跨小时 = **按行界计数**：跨过一条行界 = ±1 小时。
   公式（建议）：
   `newMinute = base + minuteDeltaOfDrag(accumDx, cellWidth) + 60 × (rowOf(pointerY) − rowOf(anchorY))`
   - `base` = 拖动开始时的 `entry.startMinute` / `entry.endMinute`（与横向一致，不反噬预览值）；
   - `accumDx` 的横向分钟口径**一字不改**（B26 · C3）；
   - `rowOf` 用**稳定布局**的行带（`rowTops`）求，指针超出网格上下沿时夹到首行 / 末行。
3. 夹取口径不变：整日 `0..1440`（`clampToDay`）、最小持续 1 分钟（`end ≥ start + 1`、`start ≤ end − 1`）。
4. 左右把手的**纵向热区**：现状是左右把手高 18px（整段高），但上下各 7px 归上下把手 ⇒ 中间只剩 4px 独占。
   本轮**不要求**加宽（加宽会与上下把手的命中层级打架）；但 worker 必须在报告里写明「左右把手的纵向拖动热区 = 段高中段 4px」，作为**观感待用户肉眼确认**项登记。

### B28-3 · 不回归（硬约束）

1. 既有四文件**逐例通过、断言一字不改**：
   `b23_timeline_test.dart`(9) / `b25_day_grid_edge_resize_test.dart`(8) / `b26_day_grid_free_minute_test.dart`(9) / `b27_day_grid_cross_row_resize_test.dart`(5) = **31 例**。
2. 整条 `Draggable` 拖拽（B23 已验收）**不得削弱**；上下把手优先于左右把手的命中层级（B27 · R1）**不得翻转**。
3. `slot_state.dart` 的 15 分钟对齐纯函数与 `clampToDay` 语义**不动**；`slot_layout.dart` 的 `yOfMinute` / `minuteAt` 数学**不动**。
4. `packages\**` **零改动**（R1）。

---

## 3. 判据（新测试必须能在**未修**的代码上判红 —— A/B 必红佐证）

新文件 `apps\desktop\test\b28_*.dart`。每条都要有**未修代码上会红**的对照。

| 编号 | 判据 | 期望 |
|---|---|---|
| **T1** | 跨 3 小时行任务（例 09:50–11:20）的「改结束时间」把手所在 `ValueKey('day-grid-handle-end-<id>')` 的矩形 **y 落在末段那一行的行带内**（`rowTops[lastRow] ≤ y < rowTops[lastRow+1]`），**不在首行行带内** | 未修时红（现在挂在首段 ⇒ 落在首行行带） |
| **T2** | 抓住末段下边界**向上**拖过 1 条行界 ⇒ 结束分钟**减少**对应小时数（按行高逐行算，不写死 44）；且 `end ≥ start + 1` | 未修时红（末段根本没有把手） |
| **T3** | 末段下边界起手**零位移** ⇒ 预览分钟 == 原分钟，预览矩形与静态矩形**逐像素重合**（不跳） | 未修时红 / 修后必须绿（B27 零跳变口径不得丢） |
| **T4** | 抓**右边界**（末段右缘）**纵向**拖 1 条行界 ⇒ 结束分钟 +1 小时；抓**左边界**纵向拖 1 条行界 ⇒ 开始分钟 +1 小时 | 未修时红（纵向拖动落在整条 `Draggable`，分钟不变） |
| **T5** | 左右把手**横向**行为不回归：右边界向右拖到小时末尾 ⇒ 自动扩展到下一个小时；左边界向左拖到小时开始 ⇒ 自动扩展到上一个小时 | 未修时绿、修后必须仍绿 |
| **T6** | 拖下边界过程中，末段下缘矩形**随指针移动**（不是纹丝不动） | 未修时红 |
| **T7** | 落库：拖过段边界后松手 ⇒ `reschedule` 恰好调用 **1 次**，参数 == 预览值 | 绿 |

**A/B 必红佐证（worker 必须实测并贴数字）**：
`git stash push -- day_grid.dart` → 只跑 b28 新测试 ⇒ 必须**红**（记 `RED_EXIT` 与每例失败形态）→ `git stash pop` 复原 → 再跑 ⇒ 绿。
`git stash list` 必须为空（工作树原本就有 B12–B27 的未提交改动，**只 stash 这一个文件**，别碰其它）。

---

## 4. 写集（独占路径）

允许修改：

- `apps\desktop\lib\src\widgets\timeline\day_grid.dart`（主）
- `apps\desktop\lib\src\widgets\timeline\slot_layout.dart`（**仅当**需要暴露行带 / 段顶查询给渲染层；**不得**改 `yOfMinute` / `minuteAt` 的数学）
- 新增 `apps\desktop\test\b28_*.dart`

明确禁止：

- `packages\core_db\**`、`packages\core_domain\**`、`packages\core_data\**`
- `slot_state.dart` 的 15 分钟对齐纯函数与 `clampToDay` 语义
- **既有测试断言**（b23 / b25 / b26 / b27 一律不改）。若实现确实必须动某条断言，先证明「原断言口径本身错」，并在 `DEVIATIONS` 里逐条说明原值 / 新值 / 理由，**由控制器另行裁定**，worker 不得自行改判。
- 取消或削弱 `Draggable` 整条拖拽
- **删任何文件**（R4）
- `git commit` / `git push`（未获授权）

---

## 5. 门禁（worker 自跑；控制器收口时再亲跑一次）

前置（R2）：① 先把 `apps\desktop\build\test_cache\build` **改名挪走**（`Move-Item`，**不删**）；
② 镜像变量**进程内**设置：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'` / `$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`；
③ `flutter test` 必须 `--concurrency 4`（默认 8 会在 `ledger_checkbox_enter_test.dart` 僵死）。

| 判据 | 期望 |
|---|---|
| `flutter analyze`（desktop） | **逐字** `No issues found!` |
| desktop 全量 `flutter test` | 基线 **1217** + 本轮新增例数，零回退 |
| core_data / core_db / core_domain | **204 / 98 / 91** |
| Dart 源卫生 | LF、无 BOM、`print(` 计数 = 0 |

冷缓存实测约 22 分钟（编译占绝对主导），别按 4 分钟估；暖缓存约 4 分钟。

---

## 6. 交付（R8 契约，缺项视为未完成）

按下列标题逐项给出，缺项不合格：

`WRITE_SET` / `DELETED_FILES` / `NEW_TESTS` / `CHANGED_EXISTING_TESTS` / `ANALYZE` / `TARGETED_TEST` / `DEVIATIONS` / `OPEN_RISKS`

- `WRITE_SET`：逐文件给绝对路径 / 字节数 / 行数 / sha16（前 16 位）。
- `TARGETED_TEST`：给「跑了哪些文件 + 各多少例 + 通过数」，不要只写 PASS。
- `ANALYZE`：必须是**逐字** `No issues found!`。
- `OPEN_RISKS`：至少登记 —— ①左右把手纵向热区只剩段高中段 4px（观感待肉眼确认）；②手势模拟 ≠ 真实鼠标（跟手感只能肉眼判）；③若选了「预览重算布局」方案，登记它对行高 / 车道重排的副作用。
