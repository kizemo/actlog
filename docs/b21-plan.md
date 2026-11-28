# B21 派工书 · B20 三条用户反馈收口

- 立项时间：B20 收口后、用户 2026-11-27 反馈轮
- 性质：**B20 的收尾修正**，不是新功能批次。目标是把目标页族（月 / 周 / 年 / 蓝图）从「半验收」推到可提交。
- 前置：B20 全部改动仍在工作树未提交（`HEAD=bb3eced` / `AHEAD=0`），B21 与之同树。

## 1. 用户四条反馈的裁决

| # | 用户原话 | 裁决 | 动作 |
|---|---|---|---|
| 1 | 月目标 / 年目标页：序号列没了，通过 | 验收通过 | 无（记录存量） |
| 2 | 月目标页「待确认草稿」块现在有真数据：存在理解错误，应当在年目标设定时拆分才出现在月目标待确认草稿；**为简化软件，这个模块还是去除** | **推翻 B20 W3 的追加裁决，整块回退** | W2 |
| 3 | 月 / 年 / 蓝图三页行尾铅笔图标全部消失 | 验收通过 | 无（记录存量） |
| 4 | 已填内容点即进编辑 | 验收通过 | 无（记录存量） |

### 反馈 2 的精确范围（不得扩大）

- **删**：月页「待确认草稿」整块 UI —— 队列列表、空态提示、灰色「确认写入草稿」按钮、派生计算、`_pending` 状态、`_confirmPending` 落库入口、相关注释（`goals_month_page.dart:25-26/79/169-175/769-824`）。
- **留**：`GoalStore.rollYearlyMonthlyDrafts`（`goal_store.dart:1072`，纯计算静态函数）及其既有测试**不删**。理由：它是无副作用的纯函数，删它会连带废掉既有测试覆盖；「模块去除」= 界面不再暴露，不是数据层能力清零。
- **留**：年页的周期格点击、月/年「方法和措施」格点击等去铅笔后的等价编辑入口**全部保留**。
- **不动**：「滚动候选」概念仍不恢复；周页仍不插入任何模块。

## 2. 用户「其它要修改内容」的裁决

### 2.1 蓝图页起止日期居中（W3）

现状：`goal_blueprint_matrix.dart:461-464` 定义 `dateStyle`（`textTheme.labelSmall` + `tokens.ink`，B19 改的字号角色）。用户要求：**垂直方向与同单元格内其他文字对齐（居中），且在单元格内居中对齐（水平居中）**。

- **不得回退 B19 的字号改动**（`labelSmall` + `tokens.ink` 必须逐字保留）。
- 只调布局：容器对齐（`alignment` / `crossAxisAlignment` / `Align`）与必要的 padding，让起止日期在自己的格子里水平 + 垂直都居中。
- 若单元格是纵向堆叠（标题在下、日期在上），「与同单元格内文字垂直对齐」= 日期与标题共享同一条基线中心，按实际结构选 `CrossAxisAlignment.center` 或 `Align`。

### 2.2 目标页编辑弹窗去「关键词」「期限」（W1）

用户理由：期限与起止日期重复。

现状：`goal_form_dialog.dart` 是 `goals_blueprint_page.dart:439` / `goals_month_page.dart:499` / `goals_week_page.dart:390` / `goals_year_page.dart:143`、`:269` **五个调用点共享**的组件。已有 `showCategory` / `showPeriod` 开关，**没有**关键词 / 期限开关。

裁决（按下述口径执行，不得自行改方向）：

1. **组件层统一移除渲染**：删除「关键词」栏（`:328-389`，key `goal-blueprint-form-keywords`）与「期限」栏（`:423`，key `goal-blueprint-form-due`）的渲染引用。四个页面视觉一致，不留分档分支。
2. **保留内部状态与保存语义**：`_keywords` / `_due` 两个 controller 不删。编辑态保存时**原样回传既有值**，绝不因为字段不可见而把库里已有的关键词 / 期限清空或改写成今天。
3. **保留全部 l10n key**：按 AGENTS.md 规则，`l10n` key 一律不删，只删渲染引用。已成为孤儿的 key 允许留着。
4. **测试**：既有断言 `goal-blueprint-form-keywords` / `goal-blueprint-form-due` 的用例改为断言**这两个 key 不存在**（`findsNothing`），不得直接删除整条用例；若有用例依赖在期限栏里输入，改为通过 `existing` 预置值验证保存语义。
5. **到期提醒语义不动**：任何依赖 `Goal.due` 的派生逻辑（提醒、排序、筛选）保持现状。

## 3. 写集表

| 棒 | 内容 | 独占写集 |
|---|---|---|
| W1 | 弹窗去关键词 / 期限 | `apps\desktop\lib\src\widgets\goals\goal_form_dialog.dart`、`apps\desktop\test\**`（弹窗相关用例） |
| W2 | 月页去待确认块 | `apps\desktop\lib\src\pages\goals_month_page.dart`、`apps\desktop\test\**`（月页相关用例） |
| W3 | 蓝图日期居中 | `apps\desktop\lib\src\widgets\goal_blueprint_matrix.dart`、`apps\desktop\test\**`（蓝图矩阵相关用例） |

- W1 与 W2 都触碰测试目录但**不同文件**；W1 还会改 `goals_month_page.dart:499` 的传参 —— 若 W1 需要改该文件，**必须先于 W2 完成**，或由 W1 只改弹窗组件不动调用点。
- **执行顺序定为 W1 →（W2 ∥ W3）**：W1 单棒，W2 / W3 文件互不重叠可同棒两 worker。
- 控制会话不写 `apps\**` / `packages\**`（R1）。

## 4. 门禁与出包口径（控制会话执行）

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze      # 期望逐字 No issues found!
```

跑全量前先把 `apps\desktop\build\test_cache\build` **改名挪走**（`Move-Item`，不删），否则挂死 OS Error 183。

```powershell
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact --concurrency 4
pwsh -NoProfile -ExecutionPolicy Bypass -File 'F:\soft\00selfmade\practilog\reports\task51-gate.ps1' -ExpectDesktopTests <当轮实测数>
```

- `--concurrency 4` 不可省（默认 8 会撞 `ledger_checkbox_enter_test.dart` 僵死）。
- 门禁**必须显式传** `-ExpectDesktopTests <当轮实测数>`，脚本内建 `$baseline=596` 不是增量。
- 基线：B20 全量 `+1129`。B21 预期**净减**若干条（弹窗两栏用例改断言、月页待确认块用例删除或改写），实测数由当轮决定，绝不套 1129。

### 出包（坑 127：严格两步）

1. `cd apps\desktop` → `flutter build windows --release`
2. `tools\build\make_installer.ps1 -Version '1.0.0'`

重编判据只比 `data\app.so` 的 sha16（`actlog.exe` 恒不变，不得作判据）。出包后装机回读 `PAYLOAD_MATCH` / `DB_UNCHANGED` 由用户或后续棒执行。

## 5. 风险回填点

1. **弹窗去期限后「新建」路径**：新建目标不再有期限输入，`Goal.due` 落库值可能恒为 null。回填时须实测「新建 → 保存 → 重开编辑」不报错、不丢其他字段。
2. **既有测试依赖期限栏输入**：W1 会暴露具体用例数，回填实测。
3. **蓝图日期居中不得改字号**：B19 的 `labelSmall` + `tokens.ink` 是独立裁决，只允许改对齐。
4. **月页删块后的空态**：待确认块去掉后月页纵向留白是否过大，属观感项，需用户肉眼验收，**不得据 widget 契约记 PASS**。
5. **净测试数下降**：门禁按当轮实测数传，不是 1129。

## 6. 收口口径

- 三条改动全部落地 + `analyze` 逐字 `No issues found!` + 全量实测数 = 门禁传入值 + 新包产出。
- 序号列 / 铅笔消失 / 点击编辑三项属 B20 已验收，B21 只做回归确认（不重做）。
- 观感项（日期居中观感、月页留白）留给用户肉眼验收，交付时明确标注「未肉眼验收」。

## 7. 实施记录（2026-11-27，三 worker 落地）

盘上回读的三个改动文件行数：`goals_month_page.dart` = **777**、`goal_form_dialog.dart` = **758**、`goal_blueprint_matrix.dart` = **1169**。

### 7.1 W1 弹窗去「关键词」「期限」

写集：`apps\desktop\lib\src\widgets\goals\goal_form_dialog.dart` + 三个测试文件。**未动任何页面调用点**（组件层统一移除，五处共享调用方零改动）。

- 删：期限整块 Row（含 `goal-blueprint-form-due`、`_pickDue`、`goal-blueprint-form-due-clear`）；关键词 TextField（`goal-blueprint-form-keywords`）；`noteAndKeywords` 列表改为单字段 `final Widget noteField`；`ExpansionTile` 标题与分叉随之收敛。
- 删死代码：`_pickerFirst` / `_pickerLast` / `_pickDue` / `_clampToPickerRange` / `_clearDue`。文件头注释改写为 B21 说明。
- 自查抓到一处重复：`if (widget.showPeriod) _periodField(t),` 一度保留两处，已删至**仅 `:417` 一处**；两个 l10n key 现仅出现在文件头注释里，无渲染点。
- 保留：`_keywords` / `_due` 两个 controller 与「编辑态原样回传」语义 —— 库里既有值不会被不可见字段清空（§2.2 第 2 条）。
- 测试：`b12_matrix_tabs_date_test.dart` 的 R2-2 / R2-3 改为「store 预置 due → UI 全量编辑保存」等价路径，并删两个死辅助函数；`task73_b8_w1_blueprint_edit_test.dart` 仅措辞收口（保留 `g.keywords == '原关键词'` 断言）；`task74_goal_edit_shared_test.dart` 的 `_formKeys` 8 → 6 并新增 `_hiddenFormKeys` 断言这两栏不在。
- worker 自跑 `flutter analyze` → 逐字 `No issues found! (ran in 8.8s)`。

### 7.2 W2 月页去「待确认草稿」块

写集：`apps\desktop\lib\src\pages\goals_month_page.dart` + `task66_goals_month_page_test.dart`。**`goal_store.dart` 零改动**（§1 裁决「`rollYearlyMonthlyDrafts` 保留」已遵守；该文件 mtime 仍早于本轮）。

- 899 → **777 行**。删：`_pending` / `_saving` / `_saved` 三个字段、`servedYearlyIds` 收集、B20 派生块、`_buildPending(t)` 调用点、`_buildPending` 与 `_confirmPending` 两个整方法。
- 保留：`_lastData` / `_addFromYearly` / `_alreadyServedYearly` / `_error` / 就地编辑入口；无 import 需清理。
- 测试：`task66_goals_month_page_test.dart` 4 条用例**全留**，原「待确认块存在 / 有内容」断言改为 `findsNothing`。
- worker 自跑 `flutter analyze` → 逐字 `No issues found! (ran in 9.4s)`。

### 7.3 W3 蓝图页起止日期居中

写集：`apps\desktop\lib\src\widgets\goal_blueprint_matrix.dart`。四处，全部是对齐属性，**无一处改字号/颜色/固定高度**：

1. `:490` `Table` 加 `defaultVerticalAlignment: TableCellVerticalAlignment.middle`（Flutter `Table` 默认 `top`，这才是垂直居中的真正着力点）。
2. `:964` 日期列外层 `Column` 的 `crossAxisAlignment` → `.center`。
3. `:972` 内层 `Column` 同上。
4. `:1023` `_periodLine` 的 `FittedBox.alignment` → `.center`。

`dateStyle` 定义 `:463` 逐字未变（仍 `textTheme.labelSmall?.copyWith(color: tokens.ink)`），满足 §2.1「不得回退 B19 字号」。连带效果：同一 Table 行里的领域列文字也从顶部吸附变居中（三列共享行高中线）—— 属同一对齐属性的必然结果，交付时已向用户说明。

### 7.4 控制会话门禁（写集外）

- 跑全量前 `Rename-Item` 把 `apps\desktop\build\test_cache\build` 挪成 `build_moved_<yyyyMMdd-HHmmss>`（不删），输出 `CACHE_MOVED`。
- 全仓 `flutter analyze` → 逐字 `No issues found! (ran in 7.1s)`，`ANALYZE_EXIT=0`。
- desktop 全量 `flutter test --reporter compact --concurrency 4` → 逐字 `All tests passed!`，**实测 `+1129`**，`TEST_EXIT=0`。与 B20 基线 1129 相比**净零**：W1 两条用例是改写而非删除、W2 四条用例全留只换断言，故条数不变。
- 门禁与出包结果见 §8。
## 8. 门禁与出包（控制会话实测，数字盘上回读）

### 8.1 门禁首跑 FAIL → 补登记 → 重跑 PASS

- 首跑：`pwsh -NoProfile -File reports\task51-gate.ps1 -ExpectDesktopTests 1129` → `GATE_VERDICT=FAIL` / `GATE_FAILURES=1` / `FAIL_ITEM=OUT_OF_SET=1`；四条 analyze 与四个包的测试数全部合格。
- 归因：脚本 `$patterns`（290 条）精确比对 29 个 status 路径，唯一未命中者是本轮新建的 `docs/b21-plan.md`。属**写集未登记**，不是代码缺陷。
- 修法：`reports\task51-gate.ps1` 的 `$patterns` 末尾补 B21 段（含 `docs/b21-plan.md`）；写入 28414 B，`LONE_LF=0` / `CRLF_PAIRS=599`。未动 `apps\**` / `packages\**`。
- 重跑：`GATE_EXIT=0` / `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1129`（= `DESKTOP_EXPECTED`）/ `CORE_DATA=204` / `CORE_DB=96` / `CORE_DOMAIN=91` / 四包 `ANALYZE=VERBATIM` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `HEAD=bb3eced` / `AHEAD=0`。

### 8.2 出包（坑 127：严格两步）

- 第一步 `flutter build windows --release`：`BUILD_EXIT=0`，`data\app.so` sha16 `C4744431DC9F5F8C` → `F3154F51A02191DE`。
- 第二步 `tools\build\make_installer.ps1 -Version '1.0.0'`：`INSTALLER_EXIT=0`；产物 `F:\soft\00selfmade\practilog\release\actlog-Setup-1.0.0_20261127-233151.exe`，**22,866,104 B**，sha16 `0DF37650EFDD2FB1`，`EXE_EXISTS=True`。
- 载荷：`payload_source_files=42` / `payload_files=36`；`excluded_paths` 为 `userdata` 下 6 个库文件。NSIS / 7z 双向校验 `Type=Nsis; Method=LZMA:23; SubType=NSIS-3 Unicode`。
- 控制台留档：`reports\b21-build-console.txt`、`reports\b21-installer-console.txt`、`reports\task51-gate\run-b21-console.txt`。

### 8.3 未验证

- 未装机回读 `PAYLOAD_MATCH` / `DB_UNCHANGED`（只能装完机跑）。
- 观感未验收：起止日期垂直居中、月页删块后是否出现大块留白 —— 模型不可读图，须用户肉眼过包，不得代判 PASS。
- 零 git 写操作：`HEAD=bb3eced` / `AHEAD=0`，改动留在工作树。