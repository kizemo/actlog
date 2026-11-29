# B30 计划：发布后版面修正 + 代码债收口（2026-11-29 立）

> 本文件 = 本批唯一计划真源。冲突优先级：**用户当轮决定 > 派工书 > 计划正文 > handoff / progress > README**（AGENTS.md §6）。
> 控制器 = root session（只写 `docs\` / `reports\` / `AGENTS.md`）；**实现只经 worker 子会话**（AGENTS.md R1）。

---

## 1. 背景

B29（台账 `docs\handoff-ledger-b9-w4.md` §11.41）已收口：commit + push + GitHub Release **v1.0.0** + README 全英化 + 5 张英文界面截图入库。HEAD = `5f28934`，远端 `main` 同值（`AHEAD=0`），tag `v1.0.0` → `8462afa`。

B29 的无头渲染截图**由控制器亲眼逐张看过**，其中目标页（周视图）暴露两处**已发布版本里就能看见的排版缺陷**（证据：`docs\task40\screenshots\goals-en.png`，本批放大件 `reports\b30-probe\goals-week-table-zoom.png`）：

- **D-1**：周表**表头**「Quadrant」在其 56 逻辑像素列内被**断词**成两行「Quadran」/「t」。
- **D-2**：周表**完成期限**数据格内「Scheduled …」被**断词**成「Schedul」/「e it」。

两项都不是「观感偏好」，而是**单词被从中间劈开**的排版错误（Flutter 在单词宽于盒子时强制硬断）。中文态不触发（表头「象限」「完成期限」短）⇒ 这是**英文态专属**缺陷，而英文界面正是 v1.0.0 对外发布口径（README 全英）。

另有两项**代码债**（AGENTS.md §7 已两批登记，挂着等裁决）：

- **D-3**：`GoalRowActions.onEdit` 在月 / 年页是「必传但永不触发」死参数（B20 起月/年页关掉行尾铅笔、编辑入口搬到「方法和措施」文字格，`GoalRowActions` 仍要求 `required this.onEdit`）⇒ 静态检查不报错，**不能**当「没坏」的证据。
- **D-4**：AGENTS.md §7 状态快照停在 B28、B29 真源只在台账 §11.41（§11.41 明确写「本轮未刷新 AGENTS.md §7 … 下轮需要时再单独做一次带备份与锚点断言的编辑」）。

**本批不做**（已实测排除或需用户裁决）：

- ❌「Dart 文件末行缺 LF」：**实测全仓 `apps\desktop\lib` + `apps\desktop\test` 约 200 个文件末行无 LF** ⇒ 是既有约定、不是缺陷；台账 B20 那句「四个文件」是抽样记录。**本批不改**（改 200 个文件 = 大面积无关 diff）。
- ❌ 英文态左导航「Learning Management」折行：**属文案 / 观感裁决**（改英文标签 or 改导航栏宽）⇒ 登记待用户裁决，**不擅自改**。
- ❌ 学习管理页（`docs\b19-plan.md` §14 有完整规格但零实现）：**大批次**，等用户拍板波次与验收口径后另起批次。

---

## 2. 目标（本批可验收的一句话）

**英文态目标页周表不得再出现断词**（表头与完成期限格单字完整显示），且**不得为修断词而把「目标」标题列挤窄**；同时清掉 `GoalRowActions.onEdit` 死参数；台账与 `AGENTS.md` §7 同步到本批真源。

---

## 3. 裁决（控制器口径，worker 不得自行扩大）

### D-1 · 表头与数据格断词的根因口径

周表固定列宽为**硬编码常量**（`goal_week_table.dart`：`orderWidth = 44` / `quadrantWidth = 56` / `dueWidth = 92` / `doneWidth = 64`，操作列 56+24=80），标题列与「服务于」列按 `flex 3 : flex 2` 分剩余空间。**表头文本没有任何 `maxLines` / `softWrap` 约束** ⇒ 单词宽于盒子时 Flutter 强制硬断 ⇒ D-1 / D-2。

**裁决**：列宽改为**按本列实际文本实测宽度自适应**（表头按表头文本、数据格按该列最长单词），**不写死语言分支、不改 l10n 文案**。中文态若实测宽度小于现常量 ⇒ **保持现常量不变**（中文态布局必须逐像素不变，防止回归）。

### D-2 · 预算与「不得挤窄标题列」

**硬约束**：调整后「目标」标题列的可用宽度 **不得低于调整前**（中文态基线 110 逻辑像素量级，英文态同宽）。若给某列加宽导致总宽超出卡片预算 ⇒ **从有余量的列回收**（顺序：先「服务于」弹性列 → 再「优先顺序」列，但**「Order」/「优先顺序」列宽不得低于其表头文字实测宽 + 4**），**不得**从标题列扣。

### D-3 · 断词修法

- 表头格：目标态 = **单词完整、单词间可折行**（不允许单词被劈开）。
- 完成期限格：目标态 = **单词完整**；日期若因宽度不够而需要换行 ⇒ **整词换行**（先「Scheduled」整体一行，日期整体下一行），**不得**把日期截断成省略号。

### D-4 · 窄屏与其它页

- 窄屏堆叠分支（`constraints.maxWidth < _sideBySideMinWidth`）**行为不变**。
- 月 / 年页表格**不在本批范围**（本批只修周表；月 / 年页若存在同类断词，**登记**到台账「未验证 / 下阶段」，不擅自改）。
- **不改**：l10n 键值与文案、列集合与列语义、既有 `ValueKey`（`goal-week-header-row` / `goal-week-order-<id>` 等）、壳层版心上限（`LedgerPaper.standardMaxWidth` / `wideMaxWidth` = 770 / 860）、上游面板（未完成月目标）的位置与宽度、其它任何页。

### D-5 · `GoalRowActions.onEdit` 死参数裁决

**裁决**：`onEdit` 由 `required` 改为**可选**；铅笔按钮仅在 `showEditButton == true` **且** `onEdit != null` 时渲染。月 / 年页**不再传** `onEdit`（行尾铅笔本就关闭）；周页照旧传 ⇒ 行为不变。宽度口径沿用既有 `GoalRowActions.widthFor(showEditButton:)` / `GoalRowActions.width` / `GoalRowActions.totalWidth`（表头预留列必须仍与行尾按钮组同宽）。
**不得**改月 / 年页既有编辑入口（「方法和措施」文字格 + 复用 key `goal-month-row-edit-<id>` / `goal-year-row-edit-<id>`）。

### D-6 · 交付面与禁止项

- 交付面 = **代码 + 用例 + 台账**；**本批不动 README**（对外文案与截图更新属发版口径，等用户裁决）。
- **禁止**：git 写操作（commit / push / tag 属人工验收点）；删除任何文件（R4，只改名）；改 `packages\**`；改壳层与其它页；放宽任何既有断言阈值。

---

## 4. 写集表（R1：控制器独占登记，worker 只许写自己那一行）

| 棒 | 写集（独占） | 内容 | 交付判据 |
|---|---|---|---|
| **W1** | `apps\desktop\lib\src\widgets\goal_week_table.dart`（改）<br>`apps\desktop\test\b30_week_table_no_word_break_test.dart`（新建） | 表头 / 完成期限格**断词修复** + 列宽按实测自适应（中文态逐像素不变） | 新用例 ≥ 4 条；英文态「Quadrant」等表头**单词完整**（断言渲染行数与单词完整性，不用「看着像」）；完成期限格**日期不截断**；标题列宽 ≥ 调整前；**A/B 必红实证**（撤掉实现 ⇒ 新用例必红，还原 ⇒ 必绿） |
| **W2** | `apps\desktop\lib\src\widgets\goals\goal_form_dialog.dart`（改）<br>`apps\desktop\lib\src\pages\goals_month_page.dart`（改）<br>`apps\desktop\lib\src\pages\goals_year_page.dart`（改）<br>`apps\desktop\test\b30_row_actions_dead_param_test.dart`（新建） | `GoalRowActions.onEdit` 死参数清理（D-5） | 新用例 ≥ 3 条：月 / 年页**不渲染**行尾铅笔；周页铅笔仍在；表头预留列宽 == 行尾实际宽；**A/B 必红实证**（把 `onEdit` 传回月页并打开铅笔 ⇒ 必红） |
| **W0（控制器）** | `docs\b30-plan.md`（本文件）<br>`docs\handoff-b30-2026-11-29.md`（新建）<br>`docs\handoff-ledger-b9-w4.md`（追加 §11.42）<br>`AGENTS.md`（§2 R3 真源行 + §7 快照，**不带 RELAY-PORT 托管块**）<br>`reports\task51-gate.ps1`（白名单补录）<br>`reports\b30-*`（门禁 / 出包 / 装机日志、探针脚本） | 计划、台账、快照、门禁白名单、证据 | 台账 §11.42 自带完整背景 / 目标 / 进度 / 裁决 / 已验证 / 未验证 / 证据路径；`AGENTS.md` 改后独立回读行数 / 字节 / sha16 / CRLF / BOM |

**写集外任何改动 = 违规**（收口前 `VIOLATIONS=0` / `OUT_OF_SET=0` 双判据）。

---

## 5. 门禁与出包口径（R2 / R3）

### 5.1 门禁（控制器亲跑，**worker 自报不算证据**）

```powershell
# ① 前置：把缓存改名挪走（不删）
Rename-Item 'F:\soft\00selfmade\practilog\apps\desktop\build\test_cache\build' 'build_b30pre'
# ② 全量（先跑一次拿当轮真实用例数）
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact --concurrency 4   # apps\desktop
# ③ 权威门禁（-ExpectDesktopTests 必须传当轮真实用例数；沿用旧数必判红）
pwsh -NoProfile -ExecutionPolicy Bypass -File 'F:\soft\00selfmade\practilog\reports\task51-gate.ps1' -ExpectDesktopTests <当轮真实数>
```

判据：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS == DESKTOP_EXPECTED` / core_data 204 / core_db 98 / core_domain 91 / 四包 analyze **逐字** `No issues found!` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。
⚠️ **不得传 `-ExcludePaths`**（B16 口径：白名单要补录，不靠排除项）；本批新增文件须**先**补进 `reports\task51-gate.ps1` 的 `$patterns`：`'apps/desktop/test/b30_*.dart'` / `'docs/b30-*.md'` / `'docs/handoff-b30-*.md'` / `'reports/b30-*'`。
⚠️ 默认并发 8 会让 `ledger_checkbox_enter_test.dart` 僵死 ⇒ **必须 `--concurrency 4`**。

### 5.2 出包（R3 严格两步）

```powershell
# ① 必须进 apps\desktop 目录内跑（仓库根跑会报 Target file "lib\main.dart" not found）
& 'F:\soft\flutter\flutter\bin\flutter.bat' build windows --release
# ② 再打安装包（该脚本**不编译**，跳过第 ① 步会产出与旧包逐字节相同的「假新包」）
pwsh -NoProfile -ExecutionPolicy Bypass -File 'F:\soft\00selfmade\practilog\tools\build\make_installer.ps1' -Version '1.0.0'
```

判据：构建树 `apps\desktop\build\windows\x64\runner\Release\data\app.so` 的 sha16 **必须与上一包不同**（启动器 `actlog.exe` 恒定，**不得作判据**）；新包落 `release\actlog-Setup-1.0.0_<ts>.exe`；**旧包改名归档**（`Move-Item` 到 `reports\_release_archive_b23\`，**不删**）⇒ `release\` 顶层**只留 1 个 exe**；装机回读 `PAYLOAD_MATCH=True` / `DB_UNCHANGED=True`（用户活库 `D:\Program Files\actlog\userdata\actlog.db` 零写入）。

---

## 6. 本批不改的既有红线（复述，供 worker 自查）

- `AGENTS.md` §7.1：圆角只用 `AppTokens.radius = 4`（禁胶囊化）；禁彩色 emoji 当图标、禁渐变、禁「圆角卡片 + 左侧彩色竖条」。
- `AGENTS.md` §8 B18 口径：状态表达唯一化；纯文本 → 图标只换呈现不换行为；命中盒 ≠ 绘制盒；可访问性不得降级。
- `AGENTS.md` §8 B16 口径：日期单元格不得折行 / 不得截断（蓝图矩阵侧；周表按 D-3 的「整词换行」执行）。
- l10n：**只增不删**；文案走既有 getter，**不得**硬编码中文。
- Dart 源：LF、无 BOM、无 `print(`；新增/修改文件不得含 `[\x00-\x08]`。
- `.ps1`：**纯 ASCII**、CRLF、无 BOM。

---

## 7. 证据路径（收口时逐条回填）

- 门禁真值：`reports\task51-gate\summary.txt`
- B30 证据目录：`reports\b30-*`（含本批探针 / 门禁 / 出包 / 装机日志）
- 断词修复前后对照件：`reports\b30-probe\goals-week-table-zoom.png`（改前）+ 本批新帧（改后）
- 台账：`docs\handoff-ledger-b9-w4.md` §11.42
- 交接：`docs\handoff-b30-2026-11-29.md`

---

## 8. 复选框（**只有控制器能打勾**；等长替换 `- [ ] ` → `- [x] `，改后字节数不变 + sha16 当场重测）

- [x] W1 交付并通过控制器复核
- [x] W2 交付并通过控制器复核
- [x] 门禁全绿（当轮真实用例数精确命中）
- [x] 出包 + 旧包归档 + 装机回读（PAYLOAD_MATCH / DB_UNCHANGED）
- [x] 台账 §11.42 追加 + `AGENTS.md` §7 快照刷新 + R3 真源行更新
- [x] 交接文档 + 一句话接力 prompt
