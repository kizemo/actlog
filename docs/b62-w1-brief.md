# B62-W1 派工书 · 新增模式保存耗时可复现基准装置（P1）

> 本文件是 W1 的**唯一实现契约**，比 `docs\b62-plan.md` 正文优先。
> 规范真源：`F:\soft\00selfmade\practilog\AGENTS.md` —— **动手前完整读**（§2 铁律 R1–R9、§5 坑速查、§7 状态快照）。
> 仓库根：`F:\soft\00selfmade\practilog`。开工时 HEAD 应为 `53256e938e2363b27e2beb172e31a1f7cd4bd246`（盘上核实）。
> 模型契约（R8，由派工方保证）：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + `effort=max`。

## §1 任务定义

为「移动端**新增模式保存耗时」**建立可复现基准装置（B61 明确推迟项，handoff-b61 §9 行 221）。

- **测量对象**：新增模式弹层 `apps\desktop\lib\src\mobile\mobile_entry_detail_sheet.dart`（B61 双模式）
  从「点保存」到「新行可在仓储读回」的耗时。
- **保存路径**：`PlanItemRepository.create(date:, title:, detail:)`
  （`packages\core_data\lib\src\repositories.dart:355`）。`mobile_data.dart` 只有 providers、无保存逻辑；
  **自行追踪弹层保存调用链**，并在报告写明测量边界（起点/终点、含不含 pumpAndSettle、含不含框架开销）。
- **交付物**：
  1. `apps\desktop\test\b62_save_latency_bench_test.dart` —— 好样本 bench：N ≥ 20 轮，每轮独立夹具
     （沿用 `b61_mobile_features_test.dart` 的在库测试先例），产出 median / p95 / max（ms）。
  2. 坏样本鉴别力测试（同文件或 `b62_save_latency_red_test.dart`）：**测试侧**注入延迟（如慢仓储包装 +50 ms 量级），
     同一装置下坏样本 p95 必须显著高于好样本 ⇒ 证明装置有鉴别力（R5：先证明能看见坏样本）。
     注入只在测试侧，**不得为坏样本改生产代码**。
  3. `reports\b62-perf\run_b62_perf.ps1` —— 一键复跑包装（**纯 ASCII + CRLF + 无 BOM**）：
     镜像进程内设置（`PUB_HOSTED_URL=https://pub.flutter-io.cn` / `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`）、
     残留进程检查（dart / dartaotruntime / flutter / flutter_tester）、
     `Rename-Item` 挪走 `apps\desktop\build\test_cache\build`（改名不删，后缀 `build.b62perf_<stamp>`）、
     跑 bench、结果写 `reports\b62-perf\result-run<k>.json` + 控制台日志文件。
  4. **两次跑批记录**：run1 / run2 各含 median / p95 / max + 环境指纹（时间、Flutter 版本、机器），落 `reports\b62-perf\`。
  5. `reports\b62-w1\w1-report.md` —— 交付报告：测量边界口径、保存调用链、新增例数（精确）、
     好/坏样本数字、两次跑批对照、偏离与实现选择、自验证据路径（全路径）。

## §2 写集（越界 = 违规）

- `apps\desktop\test\b62_*.dart`（新增）
- `reports\b62-w1\**`、`reports\b62-perf\**`（新增）
- **生产代码默认零改动**。若确需测试可见 seam 才能真实计时：仅限
  `apps\desktop\lib\src\mobile\mobile_entry_detail_sheet.dart` 的**最小**改动，且必须在 w1-report 显式声明
  （控制器复核时裁决保留与否）。优先用 `binding.runAsync()` / 测试侧包装解决，不动生产代码。
- **禁写**：`packages\**`、其余 `lib\**`、`pubspec.yaml`、`AGENTS.md`、`docs\**`、`.superpowers\**`、
  `reports\task51-gate.ps1`、其他 reports 目录、`release\**`。

## §3 实现要求

- **FakeAsync 陷阱（本任务最大坑）**：`testWidgets` 默认假异步，Stopwatch 不反映真实耗时。
  真实计时须 `binding.runAsync()` 或普通 `test()` + 真实异步夹具。**先读现有 Stopwatch 先例**
  （`apps\desktop\test\b14_tab_scale_test.dart`、`font_bundle_test.dart`、`task55_marquee_line_test.dart`）
  确认本项目做法，再定 bench 结构；报告写明选型理由。
- 基准口径：只做**同机相对基准**，不做跨机绝对结论；**不设机器相关性能硬阈值**（flake 源）；
  sanity 上限仅防挂死（宽松，如单轮 < 5000 ms）。
- 测试输出机制沿用现有先例（读上述先例文件确认）；Dart 源 **LF、无 BOM、`print(` 计数 0**。
- 每文件 ≤ 500 行；超出则拆 `b62_save_latency_bench_test.dart` + `b62_save_latency_red_test.dart`。
- **既有测试不删改**：desktop 1515 基线断言一字不动；三包 363 / 177 / 94 一字不变。
- `.ps1` 纯 ASCII + CRLF + 无 BOM（write 工具产 LF ⇒ 落盘后 .NET 转 CRLF 并字节级自检：
  NON_ASCII=0、`[System.Management.Automation.Language.Parser]::ParseInput` 0 错）；内嵌中文一律 `[char]0x....` 拼。
- 挪缓存用 `Rename-Item` + `Join-Path` 形态写进 `.ps1`（内联 `Move-Item` 被安全策略拦，坑 58③）；**不删任何文件**（R4）。

## §4 自验（worker 必跑，证据落 `reports\b62-w1\`）

1. `flutter analyze`（apps\desktop）逐字 `No issues found!` → `analyze-desktop.log`。
2. desktop 全量 `flutter test --reporter compact` → `test-desktop.log`
   （compact 用 `\r` 覆盖进度行 ⇒ 用例数取**末尾最大 +N**；期望 = 1515 + 新增例数）。
3. 三包各 `flutter test` → `test-core_data.log` / `test-core_db.log` / `test-core_domain.log`（363 / 177 / 94）。
4. `run_b62_perf.ps1` 跑两次 → `reports\b62-perf\result-run1.json` / `result-run2.json` + 控制台日志。
5. 坏样本鉴别力证据：好/坏 p95 对照数字写进 w1-report（可复跑）。
6. `git status --porcelain --untracked-files=all` 只含声明写集路径；**零 git 写操作**；
   HEAD 保持 `53256e938e2363b27e2beb172e31a1f7cd4bd246`。

工具口径：flutter = `F:\soft\flutter\flutter\bin\flutter.bat`；镜像**进程内**设置（见 §1 交付物 3）；
跑全量前先挪 `test_cache\build`（runner 已含；手动跑同样先挪）；后台长命令输出**不接管道**（坑 136）；
跑前查 dart/dartaotruntime/flutter/flutter_tester 残留进程。

## §5 禁止动作

- 零 git 写（commit / push / tag / stash / checkout 一律禁止）。
- 不出包、不抬版本、不动 `release\`、不站内替换、无 Release。
- 不改 `packages\**`、不新增依赖、不改 DB schema。
- 不删文件（只改名归档）。
- 不改 `reports\task51-gate.ps1`（控制器职权：白名单行由控制器加）。
- 不动设备/模拟器（P1 纯桌面测试层；设备留给控制器与 P2/P3）。
- 不改门禁阈值/白名单/搬缓存逻辑（人工验收点）。

## §6 验收判据（控制器复核）

1. analyze 逐字 `No issues found!`；desktop = 1515 + N（N 以盘上回读为准）；三包 363/177/94 一字不变。
2. `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`（控制器复跑 task51 门禁，
   `-ExpectDesktopTests <1515+N>` 显式传值；不带 `-WithAndroid`，Android 零改动沿用 B61 证据）。
3. **鉴别力**：坏样本 p95 显著高于好样本（数字落盘 + 可复跑）；0 命中 ≠ 装置生效。
4. **可复现**：两次跑批记录齐全；runner 一键复跑成功；结果在 `reports\b62-perf\` 文件里。
5. w1-report + 证据路径齐全，所有数字盘上可读回；生产代码改动（如有 seam）已显式声明。

## §7 已知坑（必读）

`AGENTS.md` §5 全部 + `docs\b61-plan.md` §7。本任务高频：
FakeAsync 假计时（§3）；内联 Move-Item 被拦 ⇒ .ps1 形态；compact `\r` 取末尾最大 +N；
镜像进程内设置；F 盘余量约 13.7 GB（test_cache 只改名不删）；.ps1 纯 ASCII；Dart `print(` = 0；
台账/报告数字一律盘上回读，禁凭记忆或摘要落笔（坑 100）。