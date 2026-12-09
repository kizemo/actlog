# B69 W4-V1 派工书：独立 verifier 只读复核

> 你是**独立 verifier**，不是实现者。**只读**：不得修改、创建、删除任何项目文件；
> 不得跑任何会改工作树的命令（`flutter pub get`、`dart pub get`、打包、代码生成）。
> 允许跑只读性质的验证命令（`flutter analyze`、`flutter test`、`dart test`、门禁 `.ps1` 门禁脚本）。
> **临时产物必须落在临时目录**，不得落在项目目录里。
> 仓库根 `F:\soft\00selfmade\fluxlog`（旧根 `00selfmake` 漏 d；一律绝对路径，**不切换工作目录**）。

## 1. 背景

B69 = 移动端 ⇄ PC 端局域网同步批次。全部实现由 worker 子会话落笔（R1），
控制器已亲跑过全量门禁。现在需要**一个没参与实现的独立 verifier** 做只读复核，
逐条对照盘上产物核验下列声明。**你的结论是收口前的最后一道闸。**

## 2. 必读

1. `F:\soft\00selfmade\fluxlog\AGENTS.md` 第 21–224 行（铁律 R1–R9）
2. `F:\soft\00selfmade\fluxlog\docs\b69-lan-sync-plan.md`（§4 写集表 / §7 验收判据）
3. `F:\soft\00selfmade\fluxlog\docs\handoff-b69-20261208.md`（§5 关键实现口径 / §6 已验证·推断·未验证）
4. `F:\soft\00selfmade\fluxlog\docs\b69-e1-dispatch.md`（最后一棒的派工契约）

## 3. 待核验声明（逐条给出「证实 / 证伪 / 无法判定」+ 证据路径）

| # | 声明 | 核验方式 |
|---|---|---|
| V1 | **`apps\desktop\lib\src\pages\sync_page.dart`** 的 `syncPairErrorText()` 里，`SyncErrorCodes` 的 6 个协议码（badMachineCode / badPassword / badVersion / badSignature / replayNonce / badRequest）**各有显式 case**，且既有 2 个 case 的映射未被改动 | 读源码逐字核对；确认没有 `default:` 静默吞掉已登记码 |
| V2 | G7 门禁静态腿转绿：`G7_UI_CODES_DESKTOP ≥ 3`、`G7_UI_TEXTS_DESKTOP ≥ 3`、`G7_UI_FAILURE_STATE=1`、`G7_VIOLATION_COUNT=0`、exit 0 | 亲跑 `pwsh -NoProfile -ExecutionPolicy Bypass -File 'F:\soft\00selfmade\fluxlog\tools\gates\g7_offline_usable.ps1'`，**逐字记录输出** |
| V3 | 桌面端 `flutter analyze` 逐字 `No issues found!`；`flutter test` 全绿，**用例总数 = 门禁期望数**（控制器亲跑读数，以盘上实测为准） | 在 `F:\soft\00selfmade\fluxlog\apps\desktop` 亲跑；记录**最终读数行**与退出码 |
| V4 | 四个包的 analyze 逐字 `No issues found!`，test 全绿（core_data / core_db / core_domain / core_sync） | 各自目录下 `dart analyze` + `dart test --reporter compact`，记录读数 |
| V5 | **写集纪律**：本批改动的文件全部落在 `docs\b69-lan-sync-plan.md` §4 写集表登记的路径内（含追认行）；无写集外改动 | `git -C 'F:/soft/00selfmade/fluxlog' status --porcelain -uall` 逐条比对 §4 表；`git diff --stat` 看改动范围 |
| V6 | **G5 / G6 / G8 三道门禁**现状符合台账登记（G5 PASS / G6 PASS / G8 ABSENT 且 `G8_SCAN_HITS=0`） | 亲跑 `tools\gates\g5_sync_idempotent.ps1` / `g6_schema_parity.ps1` / `g8_snapshot_recover.ps1`，记录各自主键与退出码 |
| V7 | **未分发、未抬版本**：源码版本仍是 `1.2.18+15`；`release\fluxlog-Setup-1.2.18.exe` 的字节数与 SHA256 未变；`release\_archive\` 内 4 个 exe 未被触碰；本批无 git tag / GitHub Release | 读 `apps\desktop\pubspec.yaml` 版本行；对 `release\` 下 exe 取字节数 + SHA256 并与台账登记值比对；`git tag -l`；`git log --oneline -3` |
| V8 | **测试缓存卫生**：跑全量前缓存目录被**改名**挪走而非删除（无删除）；`apps\desktop\build\test_cache` 下不得出现本轮新留下的 `build` 目录以外的意外产物 | 读目录项；对照 `reports\task51-gate.ps1` 的 `CACHE_MOVED=` 输出 |
| V9 | **台账自洽**：`docs\b69-lan-sync-plan.md` 的复选框状态与盘上事实一致（不得有「打勾但实际未过」的项）；未完成项必须显式标注 | 读计划 §7 复选框；对照你亲跑的读数 |
| V10 | **交接可续**：`docs\handoff-b69-20261208.md` 的「已验证 / 推断 / 未验证」三段与盘上一致，无「推断被写成已验证」的越界 | 读该文档 §6，与你的实测比对 |

## 4. 硬约束

- **只读**。任何需要改文件的命令（`flutter pub get`、`dart pub get`、`flutter build`、打包）**不许跑**。
  跑测试前若 `apps\desktop\build\test_cache\build` 存在，**先报告给控制器**，由控制器改名挪开（R4：不删文件）。
- **不得放宽判据**、不得改门禁脚本（`reports\task51-gate.ps1`、`tools\gates\*.ps1`、`tools\gates\g5g8\*.dart`）。
- 结论必须打到**运行时产物**上；「搜 X 得 0 命中」不能当作「X 已消失」的证明。
- 台账里出现的**具体数字**（字节数 / sha / 测试数 / 节号）必须**当场回读盘上产物**核对，不许从文档转述采信。
- 发现问题**如实登记**，不得为了让批次收口而含糊表述。

## 5. 交付（回报正文 + 落盘报告）

回报正文按 **V1…V10** 逐条给出：`证实 / 证伪 / 无法判定` + 一句话依据 + 证据路径（绝对路径），
末尾给出总判 **`V-PASS` 或 `V-FAIL`**，并列出所有**必须控制器处理**的遗留项（若有）。
**落盘由控制器执行**：你是只读角色，不得创建任何文件。请把完整报告内容（可直接复制为 markdown）写在回报正文里返回；控制器收到后落盘到 `reports\task69-v1-verify.md`（**新建**，`reports\` 已被 gitignore，不进版本库）。
