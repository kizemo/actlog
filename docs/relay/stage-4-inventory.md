# Relay Stage 4 · B39 装机 1.2.4 真机取证（install + 视觉证据 + 活库影响）

> 全部数字当场盘上回读；口径冲突时优先级 = 用户当轮指令 > AGENTS.md > docs\relay.json > docs\AGENT-RELAY.md > docs\b39-plan.md > 证据：实测 > 运行时产物 > 源码 > 文档转述。

| 项 | 值 |
|---|---|
| 环次 | stage 4 / `max_stages = 6`（台账 `current_stage=4`） |
| 本环会话 | `mvs_12f64afc35d441e0b7a4b36ad840ab9a` |
| 锁 | `docs\relay\.relay.lock` holder = 本会话（stage 4），`prev_holder = mvs_12f64afc35d441e0b7a4b36ad840ab9a` |
| 目标 | 装 1.2.4 包到真机并取判据帧；坐实「27→30 新增行归因」；窄窗溢出定性；盘点活库影响 |
| 判据 | plan §5 第 4 行 + C7/C9/C10/C11/C12 + AGENTS.md R2/R4/R5/R6/R7 |
| 上一环交付物 | `docs\relay\stage-3-inventory.md`（写集扩展行在 §0） |
| 本环写集 | 见 §0 |
| 结论 | **PASS（有 2 项如实登记的遗留：窄窗溢出定性证据链不完整、活库三项变更已裁决 = A 保持现状）** |

---

## 0. 写集表（R1：只控制器写集，`apps\` / `packages\` 零手写）

| # | 路径 | 性质 |
|---|---|---|
| 1 | `reports\b39-install\*` | 装机验证证据（含装前备份 `backup-20261201-b39\`） |
| 2 | `reports\b39-frames\*` | 真机帧（png）、运行日志、帧指纹清单 |
| 3 | `reports\b39-frames-v3.ps1` | 取帧/交互驱动脚本（续跑模式） |
| 4 | `reports\b39-patch-stage4.ps1` / `reports\b39-patch-stage4b.ps1` | 对上脚本的补丁脚本（ASCII/CRLF/无 BOM，自检通过） |
| 5 | `reports\b39-plan-diff.ps1` | plan_item 27→30 差分独立产物脚本 |
| 6 | `reports\b39-narrow-probe.ps1` | **本环新增**：窄窗探针（最小宽度取证） |
| 7 | `reports\b39-*.ps1` / `reports\b39-*.txt` | 控制器脚本与原始日志 |
| 8 | `docs\relay\stage-4-inventory.md`（本文件） | 阶段结论 |
| 9 | `docs\relay\stage-4-patch-append.json` / `-done.json` / `-next.json` | 台账 CAS 补丁 |
| 10 | `docs\relay\next-relay-prompt.txt` | 改写为 stage 5 版 |
| 11 | `docs\relay.json` | **仅经 `relay-ledger.ps1`**（禁手改） |

**控制器本环在 `apps\**` / `packages\**` 的手写行数 = 0。** 未改安装器、未改 `release\*`、未改 AGENTS.md R3 真源行、**未做任何 git 写操作**。

---

## 1. 装机验证（证据：`reports\b39-install\b39-install-verify.txt`，END=2026-12-01 01:47:17）

```
PKG=actlog-Setup-1.2.4_20261201-013949.exe BYTES=23006194 SHA16=CE438B55F13A1575
PKG_SHA_FULL=CE438B55F13A15753F1DA678A8BD08B5E9F00C0702408937EEDB01BCEBC6F244
BUILD_APPSO_BYTES=9814920   BUILD_APPSO_SHA16=C2E93BD1A4DAD046
INSTALLED_APPSO_BYTES=9814920 INSTALLED_APPSO_SHA16=C2E93BD1A4DAD046
INSTALL_EXIT=0  PAYLOAD_MATCH=1  APP_LAUNCHED=1
DB_TABLE_COUNT=24  DB_INTEGRITY=ok
DESKTOP_NAME=Default  DESKTOP_IS_DEFAULT=1
```

| 判据 | 期望 | 实测 | 判定 |
|---|---|---|---|
| 安装退出码 | 0 | `INSTALL_EXIT=0` | ✅ |
| 载荷一致（装机 app.so == stage 3 构建树 app.so） | 1 | `PAYLOAD_MATCH=1`（两侧字节 9,814,920 / sha16 `C2E93BD1A4DAD046`） | ✅ |
| app 可启动 | 1 | `APP_LAUNCHED=1` | ✅ |
| 库完整性 | ok | `DB_INTEGRITY=ok`，表 24 张 | ✅ |
| 取证桌面 | Default | `DESKTOP_NAME=Default`（非 RPA 虚拟桌面） | ✅ |

**活库保护**：装前已备份 `reports\b39-install\backup-20261201-b39\`：`actlog.db` 606,208 B / sha16 `54CC10D156144BC7`、`practilog.db` 278,528 B / sha16 `99B58331DFF90320`。**本环没有恢复/删除/清理任何用户数据**（R4 + 用户裁决：不得用撤销变更的方式"修复"验收痕迹）。

---

## 2. 活库变更逐行归因（证据：`reports\b39-install\b39-plan-item-diff.txt`，GENERATED_AT=2026-12-01 08:42:03）

`BACKUP_PLAN_ITEM_COUNT=27` → `LIVE_PLAN_ITEM_COUNT=30`，`COUNT_DELTA=3`，`ROWS ONLY IN BACKUP = none`（**没有行被删改，只增 3 行**）。

| rowid | date | title | source_type | source_id / source_todo_id | created_at | 归因 |
|---|---|---|---|---|---|---|
| 28 | 2026-12-01 | 早会 | `manual` | `01a1f1e0-0915-7376-a001-f98b9e8fdfd1` | 1796060823500 = **2026-12-01 01:47:03** | **应用自身当日循环物化**，不是 installer 写的：时间戳与启动日志 `2026-12-01T01:47:03.159341 data.layout=install dir=...` 逐毫秒对齐（同一秒），且 `source_type=manual` + 固定 `source_id` = 循环规则（对照 rowid 27「早会 2026-11-30」同形状）。installer 在 01:46:47 退出（`INSTALL_EXIT=0`），不可能在 01:47:03 写库。 |
| 29 | 2026-12-04 | 计划 | `todo` | `01a21d7c-86aa-7659-ba73-5d7ff125e3f5` | 1796085273464 = **2026-12-01 08:34:33** | **点「加入主页计划」把用户真实待办「计划」物化进 plan**。`source_type=todo` 且 `source_todo_id` == 用户真实 todo「计划」的 id ⇒ 语义明确。**成因手势未完全坐实**：存留的 run1（08:40:40 起）/ run2（08:55:13 起）点击记录只有 `(126,315)/(635,357)/(1181,493)/(114,244)/(542,1343)`，不含该按钮坐标；更早一轮的固定坐标脚本日志（`reports\b39-frames\b39-s4-frames.txt`，838 行，末行 `TYPING_FAILED`，无时间戳）**未找到** ⇒ 只能断言"08:34:33 由「加入主页计划」语义物化"，**不能断言是哪一次具体点击**。 |
| 30 | 2026-12-01 | B39FIXTURE | `todo` | `01a22f0c-50a3-79cd-957b-ae2fc4c9a03b` | 1796085665956 = **2026-12-01 08:41:05** | **本环自造夹具**（标题 `B39FIXTURE`，quadrant `Q4`）。这是破坏性验收的唯一靶子（用户偏好：破坏性验收的靶子必须是自己造的夹具）。 |

### 2.1 第 4 条改动：待办层已完成、计划层仍 pending

`DB_AFTER_TICK_FIXTURE = 01a22f0c-50a3-79cd-957b-ae2fc4c9a03b | B39FIXTURE | done | | Q4 | 1796085665955 | 1796086544036`
`DB_AFTER_PLAN_TAIL = 30 | 2026-12-01 | B39FIXTURE | todo | pending | 29 | 2026-12-04 | 计划 | todo | pending | 28 | 2026-12-01 | 早会 | manual | pending | ...`

⇒ 勾完成只写 `todo` 本体（`status=done`、`completed_at=1796086544036`），**不碰 plan_item 行**（`DB_AFTER_PLAN=30`，勾选前后都是 30；`DB_BEFORE_PLAN=30` / `DB_AFTER_PLAN=30` ⇒ **C7 成立**）。这与 `todo_pool_page.dart:356-360` 的既有注释一致（「只写 todo 本体，不碰计划行」），**是既有语义，不是 B39 缺陷**。
⇒ **清理面比原先记的更大**：夹具在待办层已消失、在计划层还挂着 `pending`，用户的今日计划里会一直挂着一条 `B39FIXTURE`。**若裁决"只清夹具"，必须同时清 `todo` 层与 `plan_item` 层两处**（见 §9）。

### 2.2 todo「第二部分」08:35:00 变 done —— **来源未坐实**

`TODO 第二部分 | done | 1796085300019 | 2026-11-28`（= 2026-12-01 08:35:00）。
证据链与缺口：① 该时间窗落在 08:34:33（rowid 29 物化）与 08:40:40（run1 起）之间；② run1/run2 的点击记录里**没有**该行坐标；③ 更早一轮（run0 / 被补丁覆盖前）的固定坐标日志**未找到**（`b39-s4-frames.txt` 只有 `NAV_OK route=MOUSE rail` 与 `TYPING_FAILED`，无点击坐标行）；④ 该时间窗内**用户本人也在同一台机器上操作活 app**，无法排除。
⇒ 诚实写法：**「来源未完全坐实」**——不能断言是本环某一次点击，也不能断言是用户本人操作。本环**不清理**该行（用户裁决：不得恢复/删除/清理活库以撤销变更）。

### 2.3 库体量最终态（勾选后回读）

`DB_AFTER_TODO = 9`（open 4 / done 5）、`DB_AFTER_PLAN = 30`、`DB_INTEGRITY = ok`；勾选前为 `TODO=9`（open 5 / done 4）、`PLAN=30` ⇒ **勾选只改 todo.status，不动 plan_item**（C7 成立）。

---

## 3. 三个判据的帧证据（全部 `sha256` 前 16 位 + 字节数，盘上回读；清单 `reports\b39-frames\b39-s4x-frame-manifest.txt`，共 91 张 png）

### 判据 A —— 简化后的新建待办表单（4 输入 + 1 按钮）

| 帧 | 字节 | sha16 | 判读 |
|---|---|---|---|
| `b39-s4x-01-pool-form.png` | 130,049 | `59A5664E5DE34E1B` | 池页表单全景 |
| `b39-s4x-02-form-crop.png` | 13,100 | `653CE324CEC453BE` | 表单区裁剪 |
| `b39-s4x-03-chips-crop.png` | 4,352 | `B8871FEDFE9A501C` | 单选芯片行裁剪 |
| `b39-s4x-04-chips-zoom.png` | 78,787 | `9A780BED8C463EB4` | 芯片行放大 |

OCR 命中（run1/run2 日志）：标题框「待办标题（必填）」@`(553,347)`、到期框「到期 yyyy-MM-dd」@`(553,416)`、按钮「加入主页计划」@`(1115,483)`（**唯一**动作按钮）；表头行「完成/标题/优先级/预估/象限/到期/动作」齐全。监控独立复核：两行单选芯片 =（紧急 | 不紧急）、（重要 | 不重要）。
⇒ **4 输入 = 2 文本框 + 2 组单选芯片**（B39 简化掉的是预估时长、开始时间、ABC 芯片行、Q1-Q4 象限芯片行）；**1 按钮 = 加入主页计划**。判据 A **PASS**。

### 判据 B —— 勾选后完成格显示 ✅

| 帧 | 字节 | sha16 | 判读 |
|---|---|---|---|
| `b39-s4x-13-ticked.png` | 132,759 | `79D975B61D988D36` | 点击复选框后整页 |
| `b39-s4x-14-cell-after.png` | 1,431 | `6CDDA9760A1167BE` | 完成格特写 |
| `b39-s4x-15-done-row.png` | 2,441 | `5F2074A4F62523AB` | 整行特写 |
| `b39-s4x-16-cell-zoom.png` | 37,315 | `7E1D5FE6A6A897B7` | 完成格放大 |

点击：`CLICK client=542,1343 screen=1214,1593`（复选框列 `DONE_COL_X=542`，夹具行 y=1335）。
像素差分：`CELL_PIXEL_DIFF=402`、`DONECOL_PIXEL_DIFF=232`（**非 0 ⇒ 完成格像素确实变了**）。
**目视核实**：完成格 = 绿色圆角方块 + 白色对勾；该行**动作列为「–」**（已完成后不再显示「捞入 / 加入主页计划」）⇒ **C10 成立**。
OCR 注意：✅ 被 Windows OCR 读成 `認`（与其它已完成行同字形），故判据 B 靠**目视裁图 + 像素差分 + DB status 三重佐证**，不靠 OCR 字形。
DB：`DB_AFTER_TICK_FIXTURE = ...|B39FIXTURE|done||Q4|1796085665955|1796086544036` ⇒ 判据 B **PASS**。

### 判据 C —— 今日页右栏：已完成项消失、未完成项齐全

| 帧 | 字节 | sha16 | 判读 |
|---|---|---|---|
| `b39-s4x-09-today-before.png` | 143,731 | `385A2AFFD77E2BFA` | 勾选前今日页 |
| `b39-s4x-10-rail-before.png` | 18,517 | `B37955E764FE4F81` | 勾选前右栏 |
| `b39-s4x-17-today-after.png` | 143,175 | `89BA9F05E8791CFF` | 勾选后今日页 |
| `b39-s4x-18-rail-after.png` | 17,223 | `5E2F284D1571F833` | 勾选后右栏 |

勾选前：`TODAY_HAS_TODOLIST=True`、`RAIL_FIXTURE_HITS=1`；右栏 OCR 含 `00B39FlXTURE@2044,433` 与 `test1 / 计划 / test / 111`。
勾选后：`TODAY_HAS_TODOLIST=True`、**`RAIL_FIXTURE_HITS=0`**、`RAIL_PIXEL_DIFF=2533`（右栏像素确实变了）；`RAIL_AFTER_HAS_JIHUA=True`、`RAIL_AFTER_HAS_TEST=True`、`RAIL_AFTER_HAS_111=True`。
⇒ **夹具从右栏消失，且「计划 / test / 111」等未完成项仍在** ⇒ 判据 C **PASS**。

**旧时代产物不得引用**：`b39-05-today-rail` 与 `reports\b39-frames\b39-frames-run.txt`（`RAIL_TODO present=0` / `RAIL_OPEN_FOUND=0 OF 5` / `OCR_LINES_RAIL=0`）属于锁会话的旧 era，结论已过期，**不作为右栏证据**；右栏证据只用上表 4 张。

---

## 4. 页头「N 条待捞」与表格行数 —— **口径说明，不是缺陷**

`todo_pool_page.dart:80-84`：`countLabel = l10n.dialogPoolAvailable(rows.where((row) => row.status == TodoStatus.open).length)`；第 81 行原注释写明「计数只算还没做完的：已完成的行留在表里是为了给 ✅，不该灌进『可用 N 条』」。
实测对齐：勾选前副标题「5 条待捞」+ 表格 9 行（5 open + 4 done）；勾选后「4 条待捞」+ 表格 9 行（4 open + 5 done）。
⇒ **副标题计 open 数、表格渲染 open+done 全量**，两者是两种语义，**不存在不一致**。本项已从开放项清单删除。

---

## 5. 窄窗横向溢出 —— **疑似成立；证据链有断点，如实登记**

### 5.1 源码侧（已坐实）

| 事实 | 位置 |
|---|---|
| 窗口最小尺寸 `minimumSize: const Size(960, 640)` ⇒ **窗口宽度永远 ≥ 960**，resize 请求低于此值会被窗口管理器钳制 | `apps\desktop\lib\src\desktop_shell.dart:207`（`setMinimumSize` 调用在 275 行） |
| 固定列宽合计 **470** = done 34 + priority 72 + est 72 + quadrant 64 + due 96 + action 132 | `todo_pool_page.dart:436-442` |
| 表头 Row **无条件**渲染 7 列：`_fixed(_wDone)` + `Expanded(标题)` + `_fixed(_wPriority/_wEst/_wQuadrant/_wDue/_wAction)` | `todo_pool_page.dart:261-267` |
| 数据行：完成列 `SizedBox(width:_wDone)` + 标题 + `SizedBox(width:_wPriority)` + `_wEst` + … | `todo_pool_page.dart:517-567` |
| **全文件 grep `SingleChildScrollView` / `scrollDirection` / `ClipRect` / `minWidth` / `maxWidth` / `ConstrainedBox` / `overflow` = 0 命中** ⇒ **既无横向滚动兜底，也无任何宽度约束** | `todo_pool_page.dart` |

### 5.2 真机侧（最小宽度下的实测）

真机窗口实测：`WINDOW_SIZE=960x640`、`CHILD_SIZE=946x633` ⇒ **客户区 946 px 就是应用允许的最窄**（`SetWindowPos` 请求 700/560 时宽度被钳在 960、只有高度生效，已实测：`PARENT_RECT_NARROW=960x900` / `CHILD_RECT_NARROW=946x893`）。

**09:23:01 那次运行**（脚本 `reports\b39-narrow-probe.ps1`，日志 `reports\b39-frames\b39-s4x-narrow2.txt`）在客户区 946 px 下滚到待办池表格，OCR dump 关键行：

```
OCR 48,167  39x19 | 完 成
OCR 108,167 39x19 | 标 题
OCR 847,167 59x19 | 优 先 级
OCR 51,283  23x22 | 認        OCR 108,283 217x21 | 咨 询 周 勇 已 排 期 14 ： 15
OCR 51,361  31x32 | 囗        OCR 108,367  43x21 | 计 划
```

⇒ 表头**只可见 3 列**（完成@48、标题@108、优先级@847），**预估 / 象限 / 到期 / 动作 4 列不在 946 px 帧内**；且数据行「–」也在 x=847（与优先级列同起点）⇒ 4 列被**裁掉**，不是响应式隐藏（源码表头无任何条件分支）。
另：标题列实测 **739 px**（48→847），而全屏帧（2496 px）标题列只有 487 px（587→1074）⇒ **窄窗下标题列反而更宽**，`Expanded` 并未按客户区收缩 ⇒ 表格的实际布局宽度（≈1243）大于客户区（946）⇒ **横向溢出方向成立**。

### 5.3 ⚠ 证据链断点（必须如实登记）

该窄窗像素帧的文件名 `b39-s4x-22-narrow-scroll1.png`（当时 sha16 `BC32747BC0319DAC`）**已被后续三轮重跑以同名覆盖**，盘上现对应的是今日页帧（sha16 `43B82FAE26AEDCA5`）；`b39-s4x-narrow2.txt` 日志同样被覆盖 ⇒ **支撑像素帧已不在盘上**，§5.2 的 OCR 文本转录自 09:23:01 那次运行的会话输出。
复现不稳定的真因：09:26/09:27/09:29 三轮重跑中，app 启动落在**今日页**，窄窗下导航变成**顶栏**（`02 待 办 池`@`(328,93)`，旧左轨消失），脚本点击顶栏项**三次都没切页**（帧 sha 不变）⇒ 至今没有稳定脚本路径在窄窗下进入待办池页。

### 5.4 结论与分歧说明

- **结论：窄窗横向溢出「疑似成立」**，但**不得**写成"已坐实"（像素帧不在盘上、复现路径未打通），也**不得**写成"不成立"。
- 与监控会话第 7 封的源码推理**存在分歧**，如实并列：监控认为"标题列是 `Expanded` 弹性列 ⇒ 宽度不够时标题省略 ⇒ 不产生横向溢出"；但**实测显示窄窗下标题列是 739 px（比全屏还宽），优先级列被推到 x=847**，说明 `Expanded` 拿到的是**比客户区更宽的可用空间**（表头 `Expanded` 与数据行 `SizedBox` 混用，可能使表头与数据行的列宽分配不一致）。按证据优先级（实测 > 源码）**以实测为准**。
- 既有缺陷还是 B39 引入：表格列宽常量（436-442）与表头结构（261-267）**不是 B39 改动**（B39 改的是新建表单简化）⇒ 即使成立也是**既有缺陷**，不计入 B39 回归。
- **交办口径**：stage 5/6 需用 `LayoutBuilder` 实测表格容器的实际宽度，定位是哪一层给了 >946 的约束；本环不为此改任何产品代码（R1：控制器不改 `apps\`）。

---

## 6. 帧门禁与"14 张同图"的诚实标注

`FRAME_TOTAL=6`、`FRAME_DUP=1`、`FRAME_BLANK=0`（脚本自检，run2 日志 308 行）。
重复对：`b39-s4x-11-pool-back` == `b39-s4x-01-pool-resume`（同 sha16 `42FD04632AC23240`、同 135,592 B）⇒ **只能作"回到池子后与 resume 时同屏"这类单状态声明**。

**14 张同图**：`b39-s4x-07-submitted-scroll0..5`（6 张）+ `b39-s4x-11-pool-back` + `b39-s4x-11-pool-back-scroll0..5`（6 张）+ `b39-s4x-01-pool-resume` = **14 张同一 sha16 `42FD04632AC23240` / 135,592 B** ⇒ **只能支持"滚动无可见效果"这一条单状态结论，绝不可当作 14 张不同帧、也不可计作 14 条证据**。

被采纳帧（sha16 互异、非空白、来自真实 app 像素）：`59A5664E5DE34E1B`、`653CE324CEC453BE`、`B8871FEDFE9A501C`、`9A780BED8C463EB4`、`385A2AFFD77E2BFA`、`B37955E764FE4F81`、`79D975B61D988D36`、`6CDDA9760A1167BE`、`5F2074A4F62523AB`、`7E1D5FE6A6A897B7`、`89BA9F05E8791CFF`、`5E2F284D1571F833`（12 张，全部互异）+ 窄窗旧帧 `06294C33BB5C1423`。

**取帧方式偏离说明（如实登记）**：stage-4 派工原文要求"用 `PrintWindow(hwnd,hdc,2)` 抓帧"，但实测 **父窗口 `PrintWindow(2)` 恒白（sha16 `70BD5B6F1881DCEC`）**，Flutter 的真实像素只在 **`FLUTTERVIEW` 子窗口**上 ⇒ 实际采用「抓 `FLUTTERVIEW` 子窗 + 该子窗的窗口 DC `BitBlt`」+ 进程内 `SetProcessDpiAwarenessContext(-4)`。这是**偏离派工原文的技术性偏离**，理由已实测坐实（父窗白帧与子窗非空帧并存）。`reports\b39-install\b39-app-window.png` 是唯一一张 `PrintWindow=True` 的父窗帧（1x1/白），只作过程留档。

---

## 7. 写集与 git 纪律（证据：监控会话只读核对 + 本环自查）

- `git status --porcelain -uall` 实测 **67** 条：`docs/` 28、`apps/` **27**、`packages/` **11**、`AGENTS.md` 1；`git diff --name-only HEAD` = 34 条，其中 **27** 条在 `apps\`/`packages\`。⇒ **工作树在 `apps\`/`packages\` 下确有未提交改动**。这些改动来自 **stage 1 的 worker 实现**（B39 待办池表单简化 + 完成勾选，`todo_pool_page.dart` 相对 HEAD 改 339 行）与更早的 B32–B38 批次，属本链设计内产物（R1：派 worker 写产品代码），**不是 stage 4 的产物**。⚠ 早先一轮「`apps\`/`packages\` 零条目」的自查结论**是错的**（过滤器误判），本节已按实测更正；正确判据是**文件 mtime**，不是 git 条目数。
- **stage 4 期间**：`apps\`/`packages\` 下**无任何 `.dart`/`.yaml` 被改动** —— 2026-12-01 07:00 之后命中数 = **0**；该两目录下最新源文件 mtime = `2026-12-01 01:38:43`（`apps\desktop\windows\flutter\ephemeral\generated_config.cmake`，stage 3 的构建副产物），最新手写源文件 mtime = `2026-12-01 01:33:57`（stage 1/3 的 worker 产出）⇒ **stage 4 控制器对产品代码的改动 = 0**。
- HEAD = `ac2baa4`；reflog 最后一条提交 = 2026-11-30 01:16；stash = 0；当前分支 `main`；两个 tag `v1.0.0`/`v1.0.1` 均为 11-29 旧物。
- ⇒ **本环未做 commit / push / tag / stash / checkout，也未做站内替换 / GitHub Release**（全部为人工验收点）。

---

## 8. 未做 / 遗留清单（如实登记，不以"已闭合"充数）

| # | 项 | 状态 | 原因 |
|---|---|---|---|
| L1 | 窄窗横向溢出的**像素帧**证据 | **未取证（证据断点）** | 支撑帧被后续重跑同名覆盖；窄窗下导航在顶栏，点击三次未切页（§5.3） |
| L2 | 「第二部分」08:35:00 变 done 的**成因** | **来源未坐实** | 更早一轮日志未找到；无法排除用户本人同时操作（§2.2） |
| L3 | rowid 29（08:34:33 物化）的**具体手势** | **手势未坐实** | 语义（`source_type=todo` + `source_todo_id`）明确，但无对应点击日志（§2 表） |
| L4 | 活库三项变更（rowid 28/29/30 + 「第二部分」done）的**用户裁决** | **已裁决 = A 保持现状**（2026-12-01 11:47:15） | 见 §9 与 `docs\relay\stage-6-inventory.md` §8；本环按用户既定裁决**不做任何恢复/删除/清理** |
| L5 | `app_log` 表查询 | **失败（已如实登记）** | `reports\b39-install\b39-plan-item-diff.txt` 末行：`LOG Error: in prepare, no such table: app_log` |
| L6 | git commit / push / tag、站内替换、GitHub Release | **未做** | 人工验收点 |
| L7 | AGENTS.md §7 / R2 基线 / R3 真源行、`docs\handoff-ledger-b9-w4.md` §11.60、plan 复选框 | **未做** | 按链协议归属 stage 5 |

---

## 9. 开放项：活库三项变更的用户裁决（交 stage 5 继续呈现）

当前活库状态（`D:\Program Files\actlog\userdata\actlog.db`）：`todo` 9 条（open 4 / done 5）、`plan_item` 30 行。

| 选项 | 动作 | 影响 |
|---|---|---|
| A（**建议**：保持现状） | 不动 | 用户数据保留本环验收痕迹；夹具 `B39FIXTURE` 会留在今日计划里（计划层 pending），需用户自行知悉 |
| B | 恢复（回滚到装前备份 `reports\b39-install\backup-20261201-b39\actlog.db`） | 会**连同用户真实待办的状态一起回滚**（「第二部分」等），风险高 |
| C | **只清夹具行** | 必须**同时清两层**：`todo` 层的 `B39FIXTURE`（已 done）+ `plan_item` 层的 rowid 30（仍 pending）。**只清一层会留下「今日计划里挂着 B39FIXTURE」的残迹** |

⇒ 本环**已按用户既定裁决执行「不撤销」**：不恢复、不删除、不清理任何行（A 为当前事实状态）。stage 5 必须把本节原样呈现给用户，stage 6 简报须再次显式呈现。

---

## 10. 本轮踩到的坑（供 stage 5/6 复用）

1. **窗口枚举要挑"可见且面积最大"的父窗**：`Find-Windows` 若把 `parent` 赋成枚举到的**任意** actlog 顶层窗（该集合含 1x1 隐藏窗），后续 `GetWindowRect` 恒 `0x0`、`SetWindowPos` 打到错窗口（旧探针 `WINDOW_BEFORE=0x0` / `RESIZE_APPLIED=False` 的真因）。
2. **最小宽度会被钳制**：`desktop_shell.dart:207` 设了 `minimumSize 960x640`；`SetWindowPos` 请求 700/560 宽时**宽度被钳在 960、只有高度生效**（实测 `PARENT_RECT_NARROW=960x900`）。
3. **窄窗下导航形态改变**：946 px 宽时左侧导航折叠成**顶栏**（`02 待 办 池`@`(328,93)`），只按 `x<=260` 找导航项的探针必然 `NAV_POOL_NOT_FOUND`。
4. **`.ps1` 里禁止中文字面量**：脚本按 UTF-8 无 BOM 存盘、被 PowerShell 5.1 读取时中文变成乱码 ⇒ `Contains('完成')` 恒 false。中文一律用码点构造（`U @(0x5B8C,0x6210)`）。
5. **字符串拼接陷阱**：`$r.X + ',' + $r.Y` 在字符串上下文会被当数字相加（报 `Cannot convert value "," to type "System.Int32"`）⇒ 用 `('{0},{1}' -f $r.X, $r.Y)`。
6. **负滚轮量**：`mouse_event` 的 `dw` 必须是 `uint32`，负值要 `+4294967296`；PS 5.1 把 `0xFFFFFFFF` 解析成 `-1`。
7. **同名覆盖会毁证据**：脚本复用固定文件名（`b39-s4x-22-narrow-scroll1.png`）时，后续重跑会把关键帧**静默覆盖** ⇒ 关键帧要用带时间戳的独立文件名。
8. **OCR 读不出 ✅**：完成格被读成 `認`；判据 B 必须靠目视 + 像素差分 + DB 三重佐证。
9. **`Get-FileHash` 在 powershell.exe 5.1 子进程不可用** ⇒ 用 `[System.Security.Cryptography.SHA256]` + `FileShare.ReadWrite`。
10. **墙钟会跳**：2026-12-01 机器 02:14 睡眠、07:51 唤醒，墙钟跳约 6 小时；判文件年龄须同时读 `Get-Date` 与 mtime，长间隔后立即 `relay-lock.ps1 -Action renew`（本环最后心跳 09:11:13）。

---

## 11. 本环产出物索引

| 文件 | 说明 |
|---|---|
| `reports\b39-install\b39-install-verify.txt` | 装机验证主证据 |
| `reports\b39-install\b39-plan-item-diff.txt` | plan_item 27→30 差分与逐行归因 |
| `reports\b39-install\backup-20261201-b39\` | 装前备份（actlog.db / practilog.db / -wal / -shm） |
| `reports\b39-frames\b39-s4x-frames-run1.txt` | 取帧第 1 轮（08:40:40） |
| `reports\b39-frames\b39-s4x-frames-run2.txt` | 取帧续跑（08:55:13，判据 A/B/C 全部命中） |
| `reports\b39-frames\b39-s4x-frames-narrow.txt` | 旧窄窗探针（09:01:35，resize 打错窗口的失败轮） |
| `reports\b39-frames\b39-s4x-narrow2.txt` | 新窄窗探针最新一轮（09:29:50） |
| `reports\b39-frames\b39-s4x-frame-manifest.txt` | 91 张 png 的 sha256 + 字节数清单 |
| `reports\b39-frames-v3.ps1` + `reports\b39-patch-stage4{,b}.ps1` | 取帧脚本与补丁脚本 |
| `reports\b39-plan-diff.ps1` | 差分脚本 |
| `reports\b39-narrow-probe.ps1` | 窄窗探针（最小宽度取证） |

---

## 12. 台账提交记录（三次独立 CAS，均先 `-DryRun` 后真提交并回读新 sha）

| 次序 | 补丁 | 提交前 ExpectSha256 | 回读新 sha256 | 结果 |
|---|---|---|---|---|
| 1 | `stage-4-patch-append.json`（`append_stage` id=4） | `7E61749190457E022BAABB2D69001CCCC4E938363BC913DD33B4732AAA12D4D7` | `62CE4B37D46CC42FC32B0B9572C17FC0DA93FC5446FBE538EEE40DAA9239F0BF` | `LEDGER_COMMITED`，stages 3→4，stage 4 = pending |
| 2 | `stage-4-patch-done.json`（`stage_done=4` + `stage_fields` + `ledger_docs_append` + `notes_append` + `bump_current_stage`） | `62CE4B37D46CC42FC32B0B9572C17FC0DA93FC5446FBE538EEE40DAA9239F0BF` | `A28BCED92BDFEC3ADD407E406C8B8299A911262786DF11F899C27DDB19B98999` | `LEDGER_COMMITED`，current_stage 4→5，sessions 3→4，notes 1→2，stage 4 = done |
| 3 | `stage-4-patch-next.json`（`next_session_id` = `mvs_bf27d08bee224c1ca022d57aa9c4dc02`） | `A28BCED92BDFEC3ADD407E406C8B8299A911262786DF11F899C27DDB19B98999` | `41160976565EF7CADC8C0DF49FC660D6989D37CCDE4377D08067B9E871BCAC2A` | `LEDGER_COMMITED`，`next_session_id` 已写 |

最终台账态（`relay-ledger.ps1 -Action status` 回读）：`status=running` / `current_stage=5` / `max_stages=6` / `stages=1..4 全 done` / `sessions=4` / `notes=2`，sha256 = `41160976565EF7CADC8C0DF49FC660D6989D37CCDE4377D08067B9E871BCAC2A`。

⚠ `append_stage` 与 `stage_done` 必须分两次提交：同一个 patch 内 `stage_done` 先于 `append_stage` 被解析，会失败 `stage_not_found`（`relay-ledger.ps1:255-261`）。台账种子原本**没有** `notes` 键（`@($null).Count` 会误报成 1），本次 `notes_append` 新建了该数组并通过 append-only 校验。

**锁转交**：`LOCK_ADOPTED holder=mvs_bf27d08bee224c1ca022d57aa9c4dc02 prev_holder=mvs_12f64afc35d441e0b7a4b36ad840ab9a stage=5`。

**第 5 环会话 id** = `mvs_bf27d08bee224c1ca022d57aa9c4dc02`（`session_create`：agent=me、model=minimax/MiniMax-M3、workspace=`F:\soft\00selfmade\practilog`，未传 effort）。

`docs\relay\next-relay-prompt.txt` 已改写为 **stage 5 版**（17,455 B）：§A 逐字收录监控 09:13 定稿里的窄窗结论句与推理原文、§C 活库三项变更的用户裁决开放项、§D 窄窗遗留与复现步骤（7 条探针坑）、§E 写集、§F 台账与后继配方、§G 纪律。
