# B70 F1 独立验证契约（V1–V10）

> 你是 **独立 verifier**。**只读**：不得修改、创建、删除项目内任何文件；不得做任何 git 写操作。
> 临时日志只落 `$env:TEMP`；不得写入 `reports\`、`docs\`、`apps\`、`packages\`、`.superpowers\`。
> 仓库根 `F:\soft\00selfmade\fluxlog`（旧根 `00selfmake` 漏 d；一律绝对路径，不切换工作目录）。
> **你不是实现者本人会话**：F1 的实现者是 task `bg_531d284c-655e-4c39-98c4-bb0c5333ad16`。
> 计划节 `docs\superpowers\plans\2026-11-07-b1-flutter-implementation.md` §71（Task 71）。
> 派工书（唯一实现契约）`.superpowers\sdd\2026-12-09-b70-mobile-home-split\brief-f1-mobile-home-split.md`。

## 0. 被验对象与基线

- 被验批次：B70 / Task 71 / W1 —— 移动端壳拆分（`mobile_home.dart` 400 行 → ≤250 行）。
- **原始快照**（控制器在派工前落的只读基线，用于逐字比对）：
  `F:\soft\00selfmade\fluxlog\.superpowers\sdd\2026-12-09-b70-mobile-home-split\pre-F1\`
  内含 4 个文件（`mobile_home.dart` / `mobile_today_tab.dart` / `mobile_records_tab.dart` / `b60_mobile_records_test.dart`）的派工前原文。
- 预期写集：`apps\desktop\lib\src\mobile\mobile_home.dart`（只许减行）、新建 `mobile_bottom_bar.dart` / `mobile_offline_shell.dart` / `mobile_entry_row.dart`、`mobile_today_tab.dart` / `mobile_records_tab.dart`（只许改 import 行）、`apps\desktop\test\b60_mobile_records_test.dart`（只许追加用例）、`reports\task71-f1-report.md`（证据报告）。
- 门禁基线（B69 收口）：desktop **1641** / core_data **363** / core_db **187** / core_domain **94** / core_sync **38**；HEAD `3fa1a64`。

## 1. V1–V10 声明

| 编号 | 声明 | 证据形态 |
|---|---|---|
| **V1** | **写集纪律**：本棒只改了上表「预期写集」里的文件，**无任何写集外改动** | `git -C <repo> status --porcelain -uall` 全文逐行核对 + 与 `pre-F1\` 快照逐文件比对；**HEAD 仍 `3fa1a64`**、`git rev-list --count origin/main..HEAD` = 0、`git stash list` 空（**零 git 写操作**） |
| **V2** | **行数收敛**：`mobile_home.dart` ≤ **250** 行；4 个新文件每个 ≤ **500** 行 | 盘上逐文件行数实测 + `b60_mobile_records_test.dart` 既有用例（400/500 上限）逐字未动（与 `pre-F1\b60_mobile_records_test.dart` 逐行比对，既有断言数字/语义**一字未改**、用例未删） |
| **V3** | **`export` 面不丢**：一条 `import 'package:fluxlog/src/mobile/mobile_home.dart'` 仍能拿到全部原有公开符号（`MobileShellOffline` / `MobileEntryRow` / `MobileBottomBar` 等） | 读 `mobile_home.dart` 的 `export` 区逐条核对 + 3 个消费者文件（`apps\desktop\lib\src\mobile_shell.dart`、`mobile_records_tab.dart`、`mobile_today_tab.dart`）**与 `pre-F1` 快照逐行相同（零改动）** + `flutter analyze` 零 issue（编译期证实 import 未破） |
| **V4** | **只搬移不改逻辑**：被搬走的符号**逐字保留**（类名 / 构造签名 / 参数名 / 默认值 / 字段 / 注释 / `///` 文档注释）；**唯一允许的改名** = `_MobileBottomBar` → `MobileBottomBar`（因跨文件可见性） | 逐符号比对 `pre-F1\mobile_home.dart` 与新文件：列出「源符号 → 目标文件 → 是否改名」对照表；**任何其它改名 / 改默认值 / 删注释 ⇒ 判红** |
| **V5** | **静态分析零 issue** | `apps\desktop` 与 core_data / core_db / core_domain / core_sync 四包 `flutter analyze` 输出**逐字** `No issues found!`（逐字比对，不许数关键词） |
| **V6** | **单测零回退** | desktop 全量 **≥ 1641**；core_data 363 / core_db 187 / core_domain 94 / core_sync 38 全绿；desktop 全量用例数以**实跑**为准 |
| **V7** | **新增用例真被执行（鉴别力）** | 用 `flutter test --plain-name <新用例名> test/b60_mobile_records_test.dart` 精确点名跑：若用例名不存在 ⇒ flutter 报 `No test found` 且退出码 ≠ 0 ⇒ **判红**；必须 rc=0 且该用例在输出中出现 |
| **V8** | **探针契约行不变** | 源码中 `b58.mobile.ready=OK screens=6 tabs=today,habits,learning,todo,sync,more db=ok` 逐字仍在；底栏 6 tab 顺序不变（`more` 最右） |
| **V9** | **移动端三条纪律 + 文件卫生** | 4 个新文件均**不 import** `window_manager` / `tray_manager` / `desktop_shell.dart`；数据从 `core_data` 仓储读、无硬编码假数据；任何一排**不写死高度**；Dart 源 **LF / 无 BOM**、`print(` 计数 = 0、`[\x00-\x08]` 计数 = 0 |
| **V10** | **无副作用** | 版本仍 `1.2.18+15`；`release\fluxlog-Setup-1.2.18.exe` 仍为唯一可分发包（23,236,670 B / sha16 `6EF3780A7D8AEE05`）未被触碰；无新 tag；`release\_archive\` 内 exe 未动；**未出包、未装机、未发布、未抬版本** |

## 2. 只读硬约束（违反即判无效）

1. **不许**修改 / 新建 / 删除项目内任何文件（含 `reports\`、`docs\`、`apps\`、`packages\`、`.superpowers\`、`AGENTS.md`）。
2. **不许**任何 git 写操作（`add` / `commit` / `push` / `tag` / `checkout` / `restore` / `clean` / `stash`）。
3. **不许**改 `reports\task51-gate.ps1` 与 `tools\gates\*.ps1`（门禁脚本不许动）；**不许**抬 `b60` 的 400 / 500 上限。
4. 跑 `flutter test` 前若 `apps\desktop\build\test_cache\build` 存在，先 `Move-Item` 改名挪走（**不删**，R4）；跑完它会被复现生成，**控制器收口时再改名挪走**（你只读，不许挪）。
5. 跑命令用 **PowerShell**（本机不是 bash）；镜像必须进程内设置：
   `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'` / `$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`；flutter 路径 `F:\soft\flutter\flutter\bin\flutter.bat`。
6. 临时日志一律落 `$env:TEMP`（可用 `$env:TEMP\fluxlog_b71_verify\`）。

## 3. 报告

- **总判**只允许三种：`V-PASS` / `V-FAIL` / `V-PARTIAL`；**必须逐条给出 V1–V10 每条的「证实 / 证伪 / 无法验证」+ 证据读数原文**（不许写「已检查」这种空话）。
- 任一条**证伪** ⇒ 总判 `V-FAIL`，并写明：证伪事实 + 复现命令 + 原始输出片段 + 建议修复方向。
- 「无法验证」必须写清**为什么无法验证**（缺什么条件），不许含糊带过。
- 报告落盘 **`$env:TEMP\fluxlog_b71_verify\v1-verify-report.md`**（**不要**写进项目 `reports\`），并在回报正文给出：总判、V1–V10 一行式结论表、关键读数（desktop 用例总数 / 四包用例数 / analyze 逐字行）、证伪项清单。
- 回报正文**只放结论与关键读数**，长日志、长 diff 留在 `$env:TEMP` 报告里。
