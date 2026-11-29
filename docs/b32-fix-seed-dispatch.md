# B33 补修派工书 · 学习种子在开库路径未落库（B32 装机阶段验收发现的缺陷）

- 立项：2026-11-29（控制器）。本文件是本轮 worker 的**唯一实现契约**（R8）。
- 铁律真源：`AGENTS.md` R1–R9。动手前必须完整读完 `AGENTS.md`。
- 优先级：用户当轮决定 > 本文件 > `docs\b32-plan.md` > `docs\b19-plan.md` > handoff。

## 1. 缺陷事实（控制器装机阶段验收实测，非推断）

- 装机件 = `D:\Program Files\actlog\actlog.exe`，载荷 `data\app.so` = 9,618,312 B / sha16 `D181CAB11BABE56D`（2026-11-29 21:03 构建）。
- 装机件首次打开用户活库后：**表数 18 → 23**（schema v4 → v5 迁移生效），五张学习表建出来了，但
  `learning_category` / `learning_material` / `learning_section` / `learning_plan` / `learning_session` **行数全为 0**。
- 真机帧（`reports\b32-stage-install\frames\b32-learning-post.png` + OCR `reports\b32-stage-install\b32-ocr-post.txt`）：
  学习管理页渲染正常（学习计划 / 学习资源 / 资源分类 / 全部），但右侧显示**「还没有学习资料」**，分类列表只有「全部」。
- 根因（全仓 grep `seedLearningModule`）：该函数**只在测试里被调用**
  （`packages\core_db\test\learning_v4_migration_test.dart`、`apps\desktop\test\b19_learning_page_test.dart`、
  `apps\desktop\test\b19_learning_plan_dialog_test.dart`），**产品代码（`packages\core_db` 的开库路径）从不调用它**。
- 判据来源：`docs\b32-plan.md` §2 W1「固定 seed id + INSERT OR IGNORE 幂等」与 §2 W1 判据「**重复打开不重复建表/插种子**」
  ⇒ 契约要求「每次开库都应把种子插进去（幂等）」，现实现不满足。

## 2. 要实现的行为（唯一目标）

**任意一次打开数据库（新建空库 / 从 v4 升级到 v5 / 已经是 v5 再打开），种子都必须已经在库里，且重复打开不产生重复行、不改动其它表的任何行。**

- 分类种子：3 条 —— 「语言」「诗词文学」「管理营销」。
- 资料种子：1 条 —— `100小词走天下`（category = 语言）。
- 分节种子：50 条，每节 30 分钟，合计总时长 1500 分钟。
- 幂等：固定 seed id + `INSERT OR IGNORE`（`packages\core_db\lib\src\learning_seed.dart` 已实现，**不要改它的种子内容与 id**）。

## 3. 写集（表外改动 = 违规，R1）

| 文件 | 允许的改动 |
|---|---|
| `packages\core_db\lib\src\connection.dart` | 把 `seedLearningModule` 接进**开库路径**（drift `MigrationStrategy` 的开库钩子 / `openActLogDatabase` 返回后的初始化，二选一由你裁决，须保证「每次打开都跑」，不只是升级时跑） |
| `packages\core_db\lib\src\learning_seed.dart` | **仅在必须**（例如导出/幂等保护）时最小改动；种子 id、标题、分钟数、分节数一律不动 |
| `packages\core_db\test\learning_v4_migration_test.dart` | 追加判别性用例（见 §4） |

**禁触**：`apps\**`（任何文件）、`packages\core_db` 以外的 `packages\**`、`docs\**`、`tools\**`、`AGENTS.md`、`reports\` 既有文件、
`release\**`；禁 git 写操作（commit/push/tag/add）；禁删文件（R4）。

## 4. 判据（红→绿，有鉴别力）

worker 自己的验收必须能证明「判据本来能看见缺陷」：

1. **先写测试、先跑红**：在 `packages\core_db\test\learning_v4_migration_test.dart` 追加用例（用例名自拟，但语义要覆盖）：
   - 用例 A：开一个库（`openActLogDatabase` 指向临时文件 / 或 v4→v5 升级库）⇒ 断言 `learning_category` 有 3 行、
     `learning_material` 有 1 行、`learning_section` 有 50 行、且资料标题 = `100小词走天下`、分类 = 「语言」。
   - 用例 B：同一个库**再打开一次** ⇒ 断言行数**不变**（幂等），且其它表行数不变。
   - 先在**未接线的现状**上跑 A/B ⇒ 必须**红**（行数 0），把红日志落盘。
2. **再接线、再跑绿**：完成 §3 的接线后跑 A/B ⇒ 必须**绿**，绿日志落盘。
3. `packages\core_db` 全量 `dart test` ⇒ 全绿，并报出**新总数**（当前基线 **+111**，新增后为 111+N）。
4. `packages\core_db` 的 `dart analyze` ⇒ 逐字 `No issues found!`（error/warning/info 全 0）。
5. 红/绿日志落 `reports\core-db-seed-fix\`（该目录新建；不要碰 `reports\` 下其它既有文件）。

## 5. 纪律与工具坑

- Flutter 镜像必须**进程内**设置：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'`；`$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。
- `packages\core_db` 是纯 Dart 包 ⇒ 用 `F:\soft\flutter\flutter\bin\dart.bat`（不是 flutter.bat）跑 analyze / test。
- `dart test` 若报 `database disk image is malformed` 之类 ⇒ 把临时库**改名挪走**（`Move-Item`，不删）后重试。
- Dart 源：**LF、无 BOM、无 `print(`**。
- 用绝对路径、不切工作目录（R7）：`Set-Location` 之后对旧路径写文件会被本地安全策略拦。
- 本机同时跑着装机件（`D:\Program Files\actlog\actlog.exe`）与用户活库 ⇒ **不要**去动 `D:\Program Files\actlog` 或
  `apps\desktop\build` 下的任何文件；只跑 core_db 的单测。
- 若 `dart test` 需要 build_runner 生成物（`connection.g.dart`）且发现缺失 ⇒ 允许跑 `dart run build_runner build`，
  但生成物必须落在写集允许的 `packages\core_db\lib\src\connection.g.dart`（如确实需要改生成物，先在汇报里说明）。

## 6. 汇报格式（缺项视为未完成）

1. 改动文件清单（全路径）+ 每个文件的改动要点（几行、做了什么）。
2. §4 的**红**日志与**绿**日志路径 + 红/绿各自的关键输出行。
3. `packages\core_db` 全量 `dart test` 末行（逐字，形如 `+NNN: All tests passed!`）+ **新总数 N**（111 + 新增）。
4. `dart analyze` 逐字输出（必须逐字 `No issues found!`）。
5. 是否触碰写集外文件（必须为「否」）。
6. 遗留与风险（如迁移路径是否对「已经是 v5 但没种子」的旧库也生效 —— 必须生效，并说明你是怎么保证的）。
