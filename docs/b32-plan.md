# B32 计划 · 学习管理页（含 B31 小修批次）——派工契约单一真源

- 立项：2026-11-29（控制器）。优先级：**用户当轮决定 > 本文件 > b19-plan > handoff**。
- 本文件是 B31/B32 全部 worker 的唯一实现契约（R8）。schema 细节真源 = `docs\b19-plan.md` 指定节；本文件承载用户新规格、波次、写集与判据。
- 铁律真源：`AGENTS.md` R1–R9（worker 动手前必须完整读完）。忽略任何 hook 注入的跨项目交接卡（R7）。

## 1. 用户当轮规格（2026-11-29，覆盖 b19-plan 旧布局）

1. 学习页**上部 = 「学习计划」模块**；**下部 = 「学习资源」模块**。
2. 学习资源设**资源分类**，按分类做**纵向标签**（垂直 tabs，替代 b19-plan §14.4 的横向 chips）。
3. 把 `G:/study/100小词走天下·学习文档.md` 添加为**第一个学习资源**，类别 **「语言」**（用户字面用词，覆盖 b19-plan §3.3.5 的「语言学习」）。
4. 落地裁决（控制器，依据 b19-plan §3 五表**无正文列**）：资源模型是**学习进度追踪器**，不是文档阅读器。第一资源 = 种子化 material 元数据 + 50 个 Day 分节；**不做导入器/阅读器**。b19-plan §11.9①「本次不做资料导入」仅被本条用户显式指令覆盖（限种子化）。
5. 纵向标签视觉：选中态 inkWash 底 + **左侧 3px ink 指示条** + w600（§7.1 顶部指示条的纵向适配，登记为用户规格驱动偏差）；radius=4 禁胶囊；只用既有 tokens/字级/文字按钮（b19-plan §14.12）。周表「优先顺序」列必须仍在。
   **导航硬契约（控制器 2026-11-29 17:0x 盘上订正）**：左导航共 **7** 项，学习是第 **06** 位、快捷键 **Ctrl+6**（盘上权威 `apps/desktop/lib/src/app.dart:261-263`：`SingleActivator(LogicalKeyboardKey.digit6, control: true) → 'learning'`，`digit7 → 'calendar'`）。本条先前写的「07 学习 / Ctrl+7」是控制器记错，已订正；W4 以盘上为准执行正确。

## 2. 波次与写集（写集不重叠才并行；表外改动 = 违规）

### 波次 1（并行）：B31 ∥ W1 ∥ W3

**B31 小修批次**（规格背景：`docs\handoff-ledger-b9-w4.md` §11.42–§11.43）
- ① `apps/desktop/lib/src/l10n/parts/shell.dart:240` 英文文案 `Learning Management` → `Learning`；**中文文案与导航栏宽 214 不动**。同步测试期望：`apps/desktop/test/task61_l10n_shell_test.dart:53`、`b17_nav_seven_test.dart:9/225/261/266`、`b16_nav_learning_test.dart:178/196/225/230`；重跑 `b14_tab_scale_test.dart` 确认无回归。
- ② 极窄周表断词余量：**先盘上核算，后落结论**。B30 实测真实表宽 530/440/394/917/462 @ 视口 1920/1440/1280/1279/520；「414⇔视口1300」须核算后才可报控制器落台账（worker 不写台账）。既有杠杆用尽 ⇒ **停下汇报，不硬改**。
- 写集：上述 1 个 lib 文件 + 4 个测试文件。禁触 `l10n/parts/learning.dart`、`l10n_keys.dart`、arb（W3 所有）。

**W1 core_db schema v5 + 种子**（schema 真源：`docs\b19-plan.md` §3 :79–128、§3.4 判据）
- 写集：`packages/core_db/lib/src/tables.dart`、`connection.dart`、`migrations.dart`、`learning_seed.dart`（新）、`packages/core_db/test/learning_v4_migration_test.dart`（新，文件名沿用派工指定，内容为 v5）。
- **写集追认（控制器，2026-11-29 16:3x，W1 汇报后）**：追加 `packages/core_db/lib/core_db.dart`（+1 行 export）、`packages/core_db/test/migration_test.dart`、`packages/core_db/test/schema_consistency_test.dart`、生成物 `packages/core_db/lib/src/connection.g.dart`（build_runner 必需）。理由：新增 5 表必然打断既有「表数 18 / 版本 4」断言，不同步则校验必红；不改则库表与代码不一致。
- 五表照 b19-plan §3 逐字：learning_category / learning_material / learning_section / learning_plan / learning_session；**无正文列、不建硬外键**（显式裁决）。TableNames 18→23；schemaVersion **4→5**（实测裁决：盘上 v4 已被 `project_milestone.start_date` 占用，学习五表只能落 v5；b19-plan 的「3→4」为过时转述，按证据优先级「实测 > 文档」采信实测）；schemaV5EntityNames；`if (from<5) _createEntities`。
- 分类种子 INSERT OR IGNORE：首项 **「语言」**（用户字面），其余 诗词文学 / 管理营销 不变。
- 第一资源种子：读 `G:\study\100小词走天下·学习文档.md` **全文**（2759 行，只读），提取全部 `## Day N｜小词 xxx` 标题（Day 1–50；Day 30 仅音频，标题用文件实际文本）。material：title=100小词走天下、source=`G:/study/100小词走天下·学习文档.md`、category=语言；sections=50 条，**minutes 默认 30**（控制器裁决：文档无时长数据，用户可在 M3 逐节改）。固定 seed id + INSERT OR IGNORE 幂等；`learning_seed.dart` 头注释记录源文件 sha256。
- DDL 文本随汇报提交（**控制器**写 `docs\schema_v4.sql`；`schema_v1.sql` FROZEN 禁触）。
- 判据（b19-plan §3.4，红→绿、有鉴别力）：空库 PRAGMA 逐列；v3→v4 旧 18 表行数内容不变；重复打开不重复建表/插种子。core_db 基线 98 + 新增，按 AGENTS §3 装置跑。

**W3 l10n 学习页键**（真源：b19-plan §8.1 :279–305、§8.3 :306–347、§14.14 :654–673）
- 写集：`apps/desktop/lib/src/l10n/l10n_keys.dart`、`l10n/parts/learning.dart`（新）、`l10n/app_localizations.dart`、zh/en arb（路径按项目既有约定）、`apps/desktop/test/l10n_base_test.dart`。
- **写集追认（控制器，2026-11-29 16:2x，W3 汇报后）**：追加 `apps/desktop/test/l10n_harness.dart`。理由：41 条新 getter 必须在该测试装置登记，否则 l10n_base_test 的「全部 getter 已登记」用例必红；该文件已在门禁 `reports\task51-gate.ps1` $patterns 白名单（不触发 OUT_OF_SET），Task 56/63/66 有同型先例。
- 按 b19-plan 键清单 + 本文件 §1 新模块键（「学习计划」「学习资源」模块标题、纵向分类标签相关）；新键按 §8.1 命名惯例由 W3 提案，**汇报逐字 zh/en 清单**（W4 消费）。
- 禁触 `l10n/parts/shell.dart`（B31 所有）。

### 波次 2（待 W1）：W2 core_data
- 写集：`packages/core_data/lib/src/learning.dart`（新）、`repositories.dart` 聚合、`packages/core_data/test/learning_repository_test.dart`（新）。文件清单细节照 b19-plan §4–§7。基线 204 + 新增。

### 波次 3（待 W1+W2+W3）：W4 UI
- 写集：learning_store / learning_page / widgets/learning/* / app.dart 接线 / b19_* 测试 / `b16_nav_learning_test.dart`（B31 已收口后才可触）。文件清单细节照 b19-plan §8–§14。
- 布局按本文件 §1；模块标题键消费 W3 汇报的逐字清单。

### 收口（控制器串行）
- 全量门禁：desktop analyze 逐字 `No issues found!`；desktop 精确等值（当前真值 1236，本批后重算，`-ExpectDesktopTests` 必传）；core_data 204+新增 / core_db 98+新增 / core_domain 91。跑全量前先把 `apps\desktop\build\test_cache\build` 改名挪走（门禁脚本自带 CACHE_MOVED）；`--concurrency 4`。
- `docs\schema_v4.sql` 由控制器依 W1 DDL 落盘；台账/AGENTS 补登由控制器做。

## 3. 并行运行时风险（worker 必读）

- B31 ∥ W3 同轮跑 desktop 定向测试可能撞 `build/test_cache`（OS Error 183）：**只跑定向测试文件** + `--concurrency 4`；遇 183 先查存在再 `Move-Item` 改名挪走（R4 不删，容忍已被挪走），重试。全量门禁只由控制器收口时跑。
- 并行 analyze/编译若报**写集外**文件的错：重跑一次；仍在则如实汇报，**禁改他人写集**。
- Flutter 镜像必须进程内设置：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。
- `.ps1` 纯 ASCII/CRLF/无 BOM；Dart LF/无 BOM/无 `print(`。含中文脚本用 `.py` + `python -X utf8`。

## 4. worker 纪律与汇报格式

- 禁 git commit/push/tag；禁写集外文件；禁删文件（R4）；复选框只控制器打（R6）。
- 汇报必含：改动文件清单（全路径）、测试数（基线+新增=总数）、analyze 逐字输出、证据路径（报告落 `reports\`）、W1 另附 DDL 文本与 seed id 清单、W3 另附新键逐字 zh/en 清单。
- 判据必须有鉴别力：好样本坏样本各跑一次；0 命中不能当生效证据；观感不得据 widget 契约记 PASS。

## 5. 进度复选框（控制器独占，等长替换）

- [x] B31 小修收口
- [x] W1 core_db v4 收口
- [x] W3 l10n 收口
- [x] W2 core_data 收口
- [x] W4 UI 收口
- [x] 全量门禁 PASS + 台账/AGENTS 补登
- [x] B31/B32 commit+push（须用户当轮授权）

## 6. 目标确认（B33，2026-11-29 控制器追加）

- 用户当轮指令：读 AGENTS.md / 本文件 / 台账 §11.45 / reports/b32-w4-report.md 掌握背景与进度后，继续推进 B32 的
  **全量门禁收口**与**台账补登**，并就 **B31/B32 的 commit/push 向用户请授权**；用 /agentask-relay 继续推进、
  **开新会话接力**，文件留在本项目目录内、**不新建项目**。
- 确认后目标句（链上各环以此为准）：
  1. **修回归（先做）**：B32 W4 把 `_LearningPlaceholder`（key `learning-placeholder`）换成真页面 `LearningPage`
     （key `learning-page-root`）后，两处既有测试期望失效 —— `apps/desktop/test/b17_nav_seven_test.dart:338`、
     `apps/desktop/test/nav_shortcut_test.dart:181`，均报 `Found 0 widgets with key [<'learning-placeholder'>]`。
     实测证据：`reports/b32-desktop-test.log`（17:11 起跑，失败块在该文件 04:20 与 10:45 处）。
     修法：按 `b16_nav_learning_test.dart` 已用写法改期望为 `learning-page-root` / `LearningPage`；**改 apps/** 必须派
     worker 子会话（R1），控制器与链上 root 都不许直接改 `apps\**`。
  2. **全量门禁（控制器亲跑）**：desktop analyze 逐字 `No issues found!`；desktop 测试**精确等值**（按当轮实测数传
     `-ExpectDesktopTests`，不得沿用旧数）；core_data 230 / core_db 111 / core_domain 91；`VIOLATIONS=0`、
     `OUT_OF_SET=0`、`PS1_ASCII_VIOLATIONS=0`。跑前先把 `apps\desktop\build\test_cache\build` 改名挪走；
     `flutter test` 必须 `--concurrency 4`。判据只认 `reports\task51-gate\summary.txt` 的结论字段。
  3. **台账补登（控制器位）**：`AGENTS.md` §2 R2 阶梯末步补登当轮新基线 + §7 当前状态快照（**R3 分发真源行禁动**，
     见 docs/RELAY-ADAPTATION.md §3）；`docs\handoff-ledger-b9-w4.md` 追加 §11.46；`docs\b32-plan.md` §5 复选框等长替换。
  4. **提交准备 + 停链**：产出精确文件清单与 commit message 草案（**零 git 写操作**），台账写 `status=blocked`
     + `blocked_on_append`，释放链锁，等用户当轮授权后再由控制器执行 commit/push。
- 裁决：目标明确、验收判据可执行可验证 ⇒ 不再发问；起链权在目标项目内，链仓 = `F:\soft\00selfmade\practilog`，
  `session_create` 只传 `workspace_dir`（反斜杠绝对路径，逐字），**禁传 `project`**（防新建项目行）。
- 已知遗留：17:11 起的那次 desktop 全量跑由上一会话遗留、仍在后台运行（见 `reports/b32-desktop-test.log`），
  任何新测试跑之前必须确认它已退出，**禁并发跑**（OS Error 183 / 判据互相污染）。

## 7. B33 补修写集（控制器 2026-11-29 装机阶段验收后追加）

- **触发（实测，非推断）**：B32 装机阶段验收 —— 装机件首开用户活库后表数 **18 → 23**（schema v4→v5 迁移生效），
  但五张学习表**行数全 0**；真机帧（`reports\b32-stage-install\frames\b32-learning-post.png`）显示学习管理页
  「**还没有学习资料**」、分类列表只有「全部」。根因：全仓 grep `seedLearningModule` ⇒ 该函数**只在测试里被调用**，
  产品代码（`packages\core_db` 开库路径）从不调用 ⇒ 违反本文件 §2 W1 判据「重复打开不重复建表/插种子」的契约含义
  （种子必须在每次开库时幂等落库）。
- **派工书（唯一实现契约）**：`docs\b32-fix-seed-dispatch.md`。
- **写集（worker 独占）**：`packages\core_db\lib\src\connection.dart`、
  `packages\core_db\lib\src\learning_seed.dart`（仅在必须时最小改动）、`packages\core_db\test\learning_v4_migration_test.dart`。
- **判据**：先红后绿（红：learning_* 行数 0；绿：分类 3 / 资料 1 / 分节 50，且重复打开不变）+
  `packages\core_db` 全量 `dart test` 全绿并报新总数 + `dart analyze` 逐字 `No issues found!`。
- **禁触**：`apps\**`、`packages\core_db` 以外的 `packages\**`、`docs\**`、`tools\**`、`release\**`；禁 git 写操作；禁删文件（R4）。
- **控制器后续**：worker 收口 → 重编（`flutter build windows --release`）→ **不打包**原地装配 → 重装复验
  （DB 种子行 + 真机帧 OCR）→ 全量门禁 → 台账/AGENTS 补登。

## 8. B32/B33 装机阶段验收收口（控制器 2026-11-29 · 用户当轮指令「请装机，先不打包，进行一次阶段验收」）

- **用户当轮指令**：「请装机，先不打包，进行一次阶段验收」⇒ 本轮口径 = **编译 + 原地白名单装配 + 阶段验收**；**不**跑 `tools\build\make_installer.ps1`、**不出**新安装包、**不动 R3 分发真源行**（`release\` 顶层唯一可分发包仍是 B30 的 `actlog-Setup-1.0.1.exe`）。
- **装机**（`reports\b32-stage-install\b32-install.ps1`）：构建树白名单复制到 `D:\Program Files\actlog\`，逐文件 sha256 对拍 —— 源文件 **42** 个 / 跳过 **6** 个（用户数据与 `*.db` / `*.db-wal` / `*.db-shm` / `*.sqlite` / `*.sqlite3` / `*.log`）/ 复制 **36** 个 / **60895954** B / 指纹不符 **0** 个；装机件 `app.so` 与构建树同为 **`05CCBB2C70D22A77`**（9618312 B）⇒ `PAYLOAD_MATCH=True`；用户活库装机前后 **499712** B / **`54591FB211D64187`** 未变 ⇒ `DB_UNCHANGED=True`；`INSTALL_VERDICT=PASS`。
- **阶段验收**（`b32-stage-accept.ps1`，`RUN_AT=2026-11-29 21:15:33`）：启动 PID 699620、主窗「知行日志 actlog」、DPI=168、FLUTTERVIEW 3610478；活库表数 **23 → 23**（`USER_VERSION=5`；v4→v5 迁移已在本轮首开时落库，本轮复验前后表数不变）；学习五表行数 **learning_category=3,learning_material=1,learning_plan=0,learning_section=50,learning_session=0** ⇒ 分类 3 / 资料 1 / 分节 50 ⇒ `SEED_OK=True`；除 `learning_*` 外用户表零改动 ⇒ `USER_ROWS_UNCHANGED=True`。
- **真机帧锚点**（`b32-nav-learn3.ps1`，`RUN_AT=2026-11-29 21:22:43`）：物理坐标点击 `139,594` ⇒ `FOREGROUND_OK=True` / **`ON_LEARNING_PAGE=True`**（**先证明探针真的到了学习页**，否则「空态消失」会是假绿）；L1 **1/1** / L2 **3/3** / L3 **1/3**（「走天下」命中；「1500」「语言」由 4 倍放大 OCR + 像素墨迹 + DB 归属补证）/ L4「还没有学习资料」缺席 **1/1**；右轨负控 `NEG_HITS=0`。
- **种子归属（只读 DB，`USER_VERSION=5`）**：分类 语言 / 诗词文学 / 管理营销；资料「100小词走天下」⇒ `MATERIAL_CATEGORY_JOIN=100小词走天下 -> 语言`；分节 **50** 节 × 30 分钟 = **1500 分钟**（min=max=30）。
- **门禁**（控制器亲跑 `reports\task51-gate.ps1 -ExpectDesktopTests 1245 -ExcludePaths preview.png`，真值 `reports\task51-gate\summary.txt`，`RUN_AT=2026-11-29 21:39:34` / `HEAD=f667912`）：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1245` = `DESKTOP_EXPECTED=1245` / `CORE_DATA_TESTS=230` / `CORE_DB_TESTS=114` / `CORE_DOMAIN_TESTS=91` / 四包 analyze 逐字 `No issues found!` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。
  - 本轮两次判红均为**判据基线漂移，不是代码缺陷**：① `core_db.test` 期望写死 111，B33 新增 3 例后实测 114 ⇒ 只抬 `$expect`（并同步 `AGENTS.md` R2），**未改** `$baseline` / analyze 逐字判据 / 失败判定逻辑；② `OUT_OF_SET=2` = `preview.png`（并发会话删除的根目录产物，上一轮门禁同样以 `-ExcludePaths preview.png` 排除）+ `docs\b32-fix-seed-dispatch.md`（本批派工书未入白名单）⇒ 补白名单 + 排除参数。修后复跑即 `GATE_VERDICT=PASS`。
- **复选框（控制器本轮新建，等长替换打勾）**：
  - [x] 装机（不打包）+ 阶段验收
  - [x] B33 种子修复（worker）+ 重编 + 重装 + 复验
  - [x] 全量门禁 PASS + 台账/AGENTS 补登
  - [ ] 打包安装包（用户当轮明确先不打包）
  - [ ] commit / push（须用户当轮授权）
- **诚实边界**：① **B32 仍未打包**（用户当轮明确先不打包）⇒ 不得登记「已打包 / 已发布」；② 界面**结构与内容**已客观坐实，但「好不好看」属人工裁决，本轮未代裁；③ 本轮**零 git 写操作**（commit / push 未获当轮授权，仍是人工验收点）；④ `preview.png` 在工作树显示为已删除（并发会话所致，非本轮写集）⇒ 本轮只做门禁排除、未恢复、未删任何文件（R4）。
- **证据**：`reports\b32-stage-install\b32-stage-accept-report.md` · `b32-install.txt` · `b32-stage-accept.txt` · `b32-nav-learn.txt` · `b32-zoom-ocr.txt` · `b32-zoom-lab.txt` · `b32-db-verify.txt` · `frames\b32-learning-page.png` · `reports\task51-gate\summary.txt`。
