# B45 计划 · 用户三条反馈（2026-12-03）

> 状态：控制器已落盘裁决，待派 1 个 worker 实现。本文件是 B45 唯一实现契约（R8）。
> 上游：B44 已收口并推送（HEAD `a0648b1`，AHEAD=0/BEHIND=0），1.2.9 已装机。
> 证据真值：`reports\b45-dbstate\report.json` + `reports\b45-dbstate\live-snapshot.db`（只读快照，探针 `reports\b45-dbstate.py` 可复跑）。本计划所有数字已于 2026-12-03 盘上回读核实。

## 0. 用户原话（当轮亲列，范围即这三条）

1. 回填学习记录，起始时长应为15分钟（1节15分钟），鼠标悬停可以显示完整的课程名称、进度；
2. 课程《用日志帮助精进》，第二节及之后，都是空的，要添加内容。请再次优化日志，在日志中补充日志和《卓有成效的管理者》、《高效能人士的7个习惯》等方面的相关内容；
3. 心态页，折线图中，高效高质和积极思维的折线颜色请进行区分，当前过于接近了。

## 1. 根因（已坐实，代码 + 用户活库双向实测）

### 1.1 第2条「第二节及之后为空」——存量库标题漂移，不是资产缺内容
- 取文机制：`apps\desktop\lib\src\widgets\learning\learning_study_body.dart` `_extractBlocks`（299–338 行）按 DB 分节标题与讲义 `## ` 标题**逐字匹配**（先剥 `（1/2）` 片后缀），`asset:` 资源第一优先级。B36 D-36-c 裁决，本轮**不改该机制**。
- 活库（`D:\Program Files\actlog\userdata\actlog.db`，user_version=9）5 个分节仍是 **B43 旧标题**、minutes 全 12；装机资产与仓库资产逐字节一致（14138 B / sha256 `97400333F23B3D2AEB06149B078A9DE3895DF8AECDBCA8680F84CE674C8B1D9B`，B44 新标题）。
- 匹配实测：第1节标题未变 ⇒ 匹配✓；第2–5节标题全不匹配 ⇒ noMatch 显示为空。
- 种子 `INSERT OR IGNORE` 不覆盖存量行 ⇒ 升级后旧标题永远留着。

### 1.2 第1条「回填时长」——写的是实际耗时，不是节时长
- `LearningBackfillWriter.write`（`apps\desktop\lib\src\data\learning_store.dart:258-287`）：`plannedStart=_minuteOf(min(at,startedAt))`、`plannedEnd=_minuteOf(at)` ⇒ 停留 60 秒自动回填只得 1–2 分钟时段。
- 调用点 `apps\desktop\lib\src\widgets\learning\learning_study_view.dart:583-595`（传 startedAt/at/materialId/sectionId/title=materialTitle）。
- 行标题口径=课程名（learning_store.dart:294-297 注释），本轮不变。
- 网格行来源 `originRef=learning:<materialId>:<sectionId>`（`slot_state.dart:393-412`），底色 `tokens.slotLearning`（`day_grid.dart:85-97`）。悬停提示现状未定位到具体 widget，worker 在 day_grid/timeline 内找现有 hover 机制。

### 1.3 第3条「折线颜色」——两常量表色相/明度接近
- `apps\desktop\lib\src\pages\mood_page.dart:497-513`：
  - `_curvePaletteLight`：fulfillment `0xFFA9691F` / efficiency `0xFF3F6B5B` / positiveMind `0xFF4A5A82` / selfEfficacy `0xFF9C5A46` / contribution `0xFF6B6A2F`
  - `_curvePaletteDark`：fulfillment `0xFFD79B54` / efficiency `0xFF74A895` / positiveMind `0xFF8E9ECB` / selfEfficacy `0xFFD08F79` / contribution `0xFFB3B168`
- efficiency 墨绿 vs positiveMind 灰蓝，观感难分。

## 2. 裁决（控制器定，worker 照办；偏离须回报理由）

### D-45-a 回填时长（第1条）
- `write` 增加 `sectionMinutes` 入参（int?，可空）；调用点传当前分节 `minutes`（种子更新后=15）。
- `plannedEnd = max(_minuteOf(at), plannedStart + (sectionMinutes ?? 15))`；结果按仓库 0–1439 口径收敛（越界夹到 1439，end<=start 时沿用 repositories 顺延 1 分钟兜底）。
- 语义：一节=15分钟是**下限**；实际学习更久则保留实际时长，不压缩用户真实时间。保留时间倒退守卫（`min(at,startedAt)` 起点口径不变）。
- 行标题口径不变（课程名，不加前缀、不用分节标题）。

### D-45-b 悬停提示（第1条）
- 仅学习来源行（originRef 前缀 `learning:`）悬停显示：**完整课程名称 + 进度**，进度形如「第x节 / 共y节 · 已完成z节」（zh），en 对应翻译。
- x=该行分节 sort_order，y=该课程分节总数，z=该课程已完成（done）分节数；从 originRef 解析 materialId/sectionId 查学习仓库。
- 进度取不到时优雅回落=只显示课程名，不抛错、不空白。
- 沿用现有 hover/Tooltip 机制与项目 l10n 约定（`l10n_keys.dart` + `parts\*.dart`，zh/en 双语）。

### D-45-c 指南扩写（第2条·内容）
- **保留 B44 五个分节标题逐字不变**（避免再漂移）：
  1. 一、多数人的日志，败在第三天
  2. 二、蓝图与目标：先想清楚要成为什么
  3. 三、待办与习惯：把"要做"拆成今天做得动的动作
  4. 四、日志页与学习：把今天摊开，把输入接住
  5. 五、复盘与心态：让记录长出下一步
  （标题内引号为 ASCII 双引号。）
- 以现版正文为基底**扩写**（不是推倒重写）：每节正文约 1500–2200 汉字，含落地练习/自问；全文目标 22621–31104 B（现版 1.6–2.2 倍）。
- 德鲁克《卓有成效的管理者》/ 柯维《高效能人士的7个习惯》按节融入，须落到 actlog 具体功能与可执行动作，不许空挂书名：
  | 节 | 融入 |
  |---|---|
  | §1 | 柯维习惯1「积极主动」（影响圈/选择自由）+ 德鲁克「认识你的时间」（记录→管理→集中）；解释日志为何败在第三天、最小启动 |
  | §2 | 习惯2「以终为始」（个人使命宣言/两次创造）+ 德鲁克「我能贡献什么」；接蓝图页与目标分解 |
  | §3 | 习惯3「要事第一」（Q2 象限/周计划日执行）+ 德鲁克「要事优先/摆脱昨天」；接待办优先级与习惯打卡证据 |
  | §4 | 德鲁克「用人之长」+ 习惯4–6「双赢思维/知彼解己/统合综效」；接日志页摊开今天、学习页接住输入、记录协作与沟通 |
  | §5 | 习惯7「不断更新」（四维度更新）+ 德鲁克「有效决策」+ 心态五维↔七习惯映射（l10n 五维说明本就用柯维术语，见 `parts\habit.dart:362-398`）；接心态页打卡与复盘长出下一步 |
- **双份逐字节一致**：`docs\learning\actlog_guide.md` 与 `apps\desktop\assets\learning\actlog_guide.md`。
- 种子常量同步（`packages\core_db\lib\src\learning_seed.dart` 165–240 常量区）：sha256/bytes/标题清单/分钟数；`learningSeedActlogGuideSectionMinutes` 12→**15**、total 60→**75**、plan daily_minutes 12→**15**（新库种子值）。

### D-45-d 存量库受控同步（第2条·修复本体）
- 在 `seedLearningModule`（learning_seed.dart:249-390）内加**定向 UPDATE**，参照 283–294 行既有先例；随 app 启动生效，用户升级即修复。
- 守卫=「固定 seed id + 当前值逐字等于已知旧种子值」才更新，**绝不覆盖用户编辑**：
  | 行 id | 字段 | 仅当当前值= | 更新为 |
  |---|---|---|---|
  | lsec-seed-actlog-2 | title | 二、日志页：把今天摊开来看 | 二、蓝图与目标：先想清楚要成为什么 |
  | lsec-seed-actlog-3 | title | 三、习惯与待办：让"做了"留下证据 | 三、待办与习惯：把"要做"拆成今天做得动的动作 |
  | lsec-seed-actlog-4 | title | 四、目标与时间：把"想做"拆到今天 | 四、日志页与学习：把今天摊开，把输入接住 |
  | lsec-seed-actlog-5 | title | 五、心态与学习：两条容易被跳过的线 | 五、复盘与心态：让记录长出下一步 |
  | lsec-seed-actlog-1..5 | minutes | 12 | 15 |
  | lmat-seed-actlog-guide | total_minutes | 60 | 75 |
  | lplan-seed-actlog | daily_minutes | 12 | 15 |
  （旧值逐字取自 `reports\b45-dbstate\report.json`，worker 动手前再核对一遍；第1节标题不变。）
- **不碰**：`learning_session` 历史（用户今天已完成第1节 minutes=12 是历史事实）、`lmat-seed-100words` 及一切非 seed 行、用户改过的任何值。
- **不做**：`INSERT OR IGNORE` 改全量 REPLACE（B44 handoff §11 议题以此方案并入，不重开）；不改 B36 D-36-c 逐字匹配机制。

### D-45-e 折线颜色（第3条）
- positiveMind 改**紫系**，深浅两档都改；与 efficiency（绿系）色相差 ≥90°；其余四色不动；五线两两可区分（含深色档）。
- 参考起点（worker 可微调，须回报最终值供控制器审）：light ≈ `0xFF7A4FA3`、dark ≈ `0xFFB78FE0`；须保证各自底色上可读。
- 更新引用旧色值的既有测试。

## 3. 写集（单 worker 串行承接全部三条；避免并行 flutter test 撞 build 缓存）

| 文件 | 改动 |
|---|---|
| `apps\desktop\lib\src\data\learning_store.dart` | D-45-a |
| `apps\desktop\lib\src\widgets\learning\learning_study_view.dart` | D-45-a 调用点传 sectionMinutes |
| `apps\desktop\lib\src\widgets\timeline\day_grid.dart`（及悬停宿主 widget，若在他处须在回报中声明） | D-45-b |
| `apps\desktop\lib\src\l10n\l10n_keys.dart` + 相关 `parts\*.dart` | D-45-b zh/en |
| `apps\desktop\lib\src\pages\mood_page.dart` | D-45-e |
| `packages\core_db\lib\src\learning_seed.dart` | D-45-c 常量 + D-45-d 定向 UPDATE |
| `apps\desktop\assets\learning\actlog_guide.md` | D-45-c 扩写 |
| `docs\learning\actlog_guide.md` | D-45-c 同步（逐字节一致） |
| 测试：`packages\core_db\test\`、`packages\core_data\test\`、`apps\desktop\test\`（b43/b44 既有文件更新或新建 b45 文件） | 见 §4 |

写集外一律不动。`packages\core_data\lib\src\repositories.dart` 预期不改（0–1439/顺延兜底已具备）；若确需改，回报声明。

## 4. 验收判据（硬数字，R2/R5）

1. `flutter analyze`（apps\desktop）逐字 `No issues found!`；packages 按 AGENTS §3 装置跑。
2. 四套测试全绿，**精确等值**：基线 desktop **1382** / core_data **340** / core_db **171** / core_domain **94** + 本轮增量；worker 回报每套实测末尾 `+(\d+)` 数。
3. 新增判别性测试（好/坏样本各一，0 命中须先证判据有牙）：
   - 存量库夹具（B43 旧标题/12分钟）→ 跑 seed 后标题=B44、minutes=15，`_extractBlocks` 五节全取到正文；
   - 守卫夹具：用户改过的标题/分钟数 → seed 后**原样不动**；
   - 新库夹具 → 直接新种子（15/75/15）；
   - 回填时长：实际 2 分钟 ⇒ 15 分钟时段；实际 25 分钟 ⇒ 25 分钟；sectionMinutes=null ⇒ 15；23:5x 越界收敛；
   - 悬停提示 widget 测试：学习行显示课程名+进度；进度缺失回落课程名；非学习行不受影响；
   - 色板测试：五线两两不同、positiveMind 与 efficiency 色相差 ≥90°、深浅两档都断言。
4. 指南双份 sha256 一致；种子常量（bytes/sha256/标题/分钟）与盘上文件一致；全文字节数落在 22621–31104。
5. 跑 desktop 全量测试前先 `reports\b44-move-testcache.ps1` 挪缓存（Move-Item 改名，不删，否则 OS Error 183）。
6. 镜像进程内设置：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。

## 5. worker 禁令

- 禁一切 git 写操作（add/commit/push/tag/checkout/rm）；只读 git 允许。
- 不碰 `release\`、不出包、不装机、不抓屏（控制器后续阶段做）。
- 不删文件（R4，改名归档）；不写项目目录外（R7）；不读跨项目交接卡 `E:/Users/Duanyi/.minimax/.minimax/maintenance/task-state/LATEST.md`。
- 新建 `.ps1` 纯 ASCII/CRLF/无 BOM；优先复用既有装置。
- 复选框只控制器打（R6）；worker 不改本计划的勾选状态。

## 6. 控制器后续（非 worker 职责，按序）

1. 复核 worker 回报 → 跑门禁 `reports\task51-gate.ps1 -ExpectDesktopTests <当轮数>`（真值 `reports\task51-gate\summary.txt`；新测试文件路径按需 `reports\b44-register-gate-patterns.ps1` 登记）。
2. 出包 `reports\b44-build.ps1 -Version 1.2.10` → 装机 `reports\b43-closeout\b43-install.ps1`（先哈希 userdata 再杀进程；装机前重哈希活库，B44 时点值 `9EE988D4…` 已过期）。
3. 打包态取证（`b43-capture4.ps1 -Mode steps`，先确认 Default 桌面，探针 `reports\task29-desktop-check.ps1`）：①第2节正文可见 ②15分钟回填行+悬停提示 ③心态页五色可分。取不到如实登记未做。
4. 台账 `docs\relay\relay-ledger.ps1` notes_append（DryRun→CAS commit）→ AGENTS §7 回填 → `docs\handoff-b45-*.md` 落盘（自带完整全文）→ 回答正文给一句话接力 prompt → commit+push（英文 subject，R9；严禁 `git add -A`，未跟踪中文参考文档保持未跟踪）。
5. 发布类动作（git tag / 站内替换 / GitHub Release）须用户当轮明确授权，不自动做。

## 7. 执行记录（控制器回填）

- [x] worker 回报收讫（四套用例数 / analyze / 色值 / 指南 bytes+sha256）
- [x] 门禁 PASS（精确等值）
- [x] 1.2.10 出包 + 装机 PASS（release\ 顶层 exe 恒 1）
- [x] 打包态取证（或如实登记未做）
- [x] 台账 + AGENTS §7 + handoff-b45 + commit+push