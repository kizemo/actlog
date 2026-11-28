# B27 派工书 · 修 D2「起止点拖不到上一行/下一行」

## 0. 背景与验收口径

B26 装机后用户肉眼验收，三条缺陷里唯一未过的是 **D2**：鼠标长按拖动时间条的**起始或终止时间点**，拖不到上一行/下一行（用户要求支持**多行**，可跨越当前小时行）。D1（时间轴自由分钟）、D3（标题就地编辑）用户未指为问题，本轮**不得重开**。

控制器只读复核基线（以下事实均已实测，worker 不需重证，但可在代码里核对行号）：

- 文件 `apps/desktop/lib/src/widgets/timeline/day_grid.dart`，现 sha16 `0CC79EE6C56A50CC`。
- `slot_state.dart` 的 15 分钟对齐纯函数与 `clampToDay` 语义**已正确**，本轮不动。
- `SlotLayout.yOfMinute`（`slot_layout.dart:258`）与 `minuteAt`（`:269`）**互逆**，且跨行连续：两者都按 `rowTops` / `rowHeights` 分段线性换算。**换算层没有 bug**，不要去改它。

## 1. 已坐实的三处机械缺陷

### 缺陷 1（主因）· 命中层级倒挂：左右把手压住了上下把手

- 上下把手挂在**段内** `Stack`（`day_grid.dart:736-751`，`Positioned` top:0 / bottom:0，height 7）。
- 左右把手挂在**网格级** `Stack`（`day_grid.dart:529-530`，`for (seg) ..._edgeHandlesOf(...)`），位置排在**所有段之后**。
- Flutter 的 `Stack` 命中测试是**子节点逆序**（最后加入的最先命中）⇒ 网格级左右把手优先于整个段 ⇒ 也优先于段内的上下把手。
- 左右把手贴在段的左/右缘、高度占满段（18px）。因此用户在**段的左上角 / 右上角**（也就是视觉上的「起始时间点 / 终止时间点」）按下时，命中的是横向把手 ⇒ 走 `onHorizontalDragUpdate` ⇒ 只能改列，**纵向拖动完全无效**。
- 这正是用户「抓起始/终止点往上下拖没反应」的直接形态。

### 缺陷 2 · 纵向基准错位：一按下去就带偏移

- `_beginResize`（`:1361-1363`）取 `_resizeOriginY = layout.yOfMinute(startMinute | endMinute)`，那是**时间轴**上的 y。
- 但段在纵向是**行顶对齐**（`slot_layout.dart:301 segmentTop` = `rowTops[row] + kLaneContentInset`，Task 53 的有意设计），把手实际画在**行顶**。
- 两者最大相差近一行（44px）。`_updateResize`（`:1380`）却用 `minuteAt(_resizeOriginY + accum)` 取**绝对落点** ⇒ 一按下就带着这个偏移，拖 1px 可能跨掉一整行，或拖半行毫无反应。

### 缺陷 3 · 热区被挤：边缘带只剩 4px 给「整条拖拽」

- 段高恒 `kLaneContentHeight = 18`（`segmentHeight`，`:319`）。上下各 7px 热区后，中间只剩 4px。
- 办公鼠标精度下，用户很容易落在中间 4px ⇒ 命中 `Draggable`（`:677`）⇒ 整条被拖成换列/换车道，纵向同样无反应。

## 2. 修复要求

### R1 · 命中优先级（缺陷 1）

让「段的上下边缘带」**永远**赢过「左右把手」。二选一，worker 自选并在报告里说明理由：

- **方案 a（推荐）**：把上下把手从段内 `Stack` 移到**网格级 `Stack`**，排在 `_edgeHandlesOf` 之后（最后加入 ⇒ 最先命中）。
- **方案 b**：保留段内，但把左右把手的 `Positioned` 纵向内缩，避开上下各 7px（`top: 7` / `bottom: 7`）。

推荐 a 的理由：z 序是显式的、不依赖「左右把手恰好有多高」这种间接约束；而且上下把手移出段内 `Stack` 后，`Draggable` 也不可能再抢到边缘带。

**硬约束（B25 踩过的坑）**：上下把手移出段内 Stack 后，`_resizingId == entry.id` 的「拖动中恒挂载」语义必须保持 —— 承载手势的那个 `GestureDetector` 一旦移出树，`onVerticalDragEnd` 就不会触发，写入直接丢失（表现为「拖完松手没保存」）。移到网格级时仍按 id 判定挂载，且该 id 的把手必须落在**当前预览矩形**的边上（不能落回静态矩形，否则正在抓的那条线会从指针下滑走）。

### R2 · 纵向换算改成「相对位移差分」（缺陷 2）

消除零位移跳变：

- `_beginResize` 记录 `_resizeAnchorY` = 把手的**实际顶部像素**（取 `_segmentRectFor(seg).top` 或 `segmentTop(seg)`，二选一，含义必须在注释里写死）与 `_resizeBaseMinute` = `startMinute | endMinute`。
- `_updateResize` 改为：

```
raw = clampToDay(
  _resizeBaseMinute
  + (layout.minuteAt(_resizeAnchorY + accum) - layout.minuteAt(_resizeAnchorY)));
```

- 硬判据：`accum == 0` 时 `raw` **严格等于** `_resizeBaseMinute`，不得有 ±1 漂移。
- 跨行必须连续：拖过 `rowTops` 边界时 `raw` 单调，不出现回跳（`minuteAt` 分段线性且行间连续，差分天然满足；但行高为 0 的行要保留既有 `rowHeight <= 0` 的退化保护语义）。
- **横向分支一字不改**：`_resizeHorizontal == true` 时仍走原来那套 `_resizeOriginX` / `_resizeAccumDx` / `minuteDeltaOfDrag`。

### R3 · 热区（缺陷 3）

上下各 7px 可以保留，但：

- 段高 ≥ 18px 时上下边缘带**不得重叠**（当前 7+7=14 < 18，成立，需有测试钉住）。
- 若采用方案 b，左右把手的纵向内缩量必须是 7px。
- 中间剩余区域继续留给 `Draggable` 整条拖拽，**不得**取消整条拖拽（那是 B23 已验收的能力）。

### R4 · 跨多行（用户明确要求）

一次拖动可跨 ≥2 个小时行。行高被并发撑高时（`rowHeight > 44`），同一分钟对应的像素随行高变化 —— 预览与落库必须同源（B26 · C4）。

## 3. 判据（新测试必须能在**未修**的代码上判红）

- **T1 命中倒挂**：从「段左上角内 2px」起手，纵向移动 30px，断言走的是纵向 resize（`_resizeHorizontal == false` 且起止分钟发生变化）；未修时应命中的是横向把手或整条拖拽。若私有状态不可达，改断言「松手后 `reschedule` 收到的 `startMinute` 变了」。
- **T2 零跳变**：按下后 `moveBy(Offset.zero)` 或 1px 内位移，断言预览起止**仍等于原起止**。
- **T3 跨多行**：把 07:07–07:52 的 start 上拖 2.5 行像素，断言 `startMinute` 落在 05:xx 且与像素换算一致（按行高逐行算，不许写死 44）。
- **T4 横向不回归**：`b25_day_grid_edge_resize_test.dart` 与 `b23_timeline_test.dart` 全部断言原样通过，**不得修改既有断言**。
- **T5 续段落库**：拖过段边界后松手，`reschedule` 恰好调用 **1 次**，参数等于预览值。

## 4. 写集

允许修改：

- `apps/desktop/lib/src/widgets/timeline/day_grid.dart`（主）
- `apps/desktop/lib/src/widgets/timeline/slot_layout.dart`（仅当需要把 `segmentTop` 暴露给网格级把手用；不得改 `yOfMinute` / `minuteAt` 的数学）
- 新增 `apps/desktop/test/b27_*.dart`

明确禁止：

- `packages/core_db/**`、`packages/core_domain/**`、`packages/core_data/**`
- `slot_state.dart` 的 15 分钟对齐纯函数与 `clampToDay` 语义
- 既有测试断言（除非能证明原断言口径本身错，且必须在 `DEVIATIONS` 里逐条说明）
- 取消或削弱 `Draggable` 整条拖拽

## 5. 门禁前置（照做，别踩）

1. 先把 `apps\desktop\build\test_cache\build` 改名挪走（`Move-Item`，**不删**）。
2. 镜像变量必须**进程内**设置：`PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL`。
3. `flutter test` 必须 `--concurrency 4`；`flutter analyze` 期望逐字 `No issues found!`。
4. 桌面基线 **1212**（B26 后），core_data 204 / core_db 98 / core_domain 91。本轮预期桌面 = 1212 + 新增用例数。

## 6. 交付（R8 契约，缺项视为未完成）

`WRITE_SET` / `DELETED_FILES` / `NEW_TESTS` / `CHANGED_EXISTING_TESTS` / `ANALYZE` / `TARGETED_TEST` / `DEVIATIONS` / `OPEN_RISKS`

`ANALYZE` 必须是逐字 `No issues found!`；`TARGETED_TEST` 要给「跑了哪些文件 + 各多少例 + 通过数」，不要只写 PASS。