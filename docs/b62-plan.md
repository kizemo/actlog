# B62 计划 · 性能基准装置 / 纯视觉 labelText 批 / arm64 真机闭合

> 批次：B62
> 立项日期：2026-12-05
> 前置：B61（移动端功能增量三件，已提交推送 `53256e9`，desktop 测试基线 1515）
> 规范真源：`AGENTS.md`（§2 铁律 R1–R9、§5 坑速查、§7 状态快照）
> 本文件是 B62 的进度台账；复选框只有控制器（root session）可以打勾。

## §0 控制器判断（执行顺序，用户已授权）

用户当轮指令：「B62 方向（T3 性能基准 / arm64 真机闭合 / 纯视觉 labelText 批），根据你推荐的顺序执行这几项任务。」
控制器推荐顺序 = **P1 性能基准装置 → P2 纯视觉 labelText 批 → P3 arm64 真机闭合**；
用户问卷（`ask_2782de6a238aa93be7618a41`）已答「按控制器推荐顺序执行」。

顺序理由：

| 项 | 排序 | 理由 |
|---|---|---|
| P1 性能基准装置 | 先做 | 纯工程、无外部依赖，可全自动跑门禁；先立可复现基线，后续批有耗时对照 |
| P2 纯视觉 labelText | 第二 | 实现可先行、观感取证用模拟器帧；**最终观感须用户肉眼裁决**（B60 遗留⑤），裁决前不视为闭合 |
| P3 arm64 真机闭合 | 最后 | 依赖用户提供 arm64 硬件（本机 adb 仅 `emulator-5554` x86_64）；无硬件则挂起，如实记未做 |

**命名消歧**：handoff-b61 §9 行 221 的「T3 性能基准」= B61 明确推迟的**性能基准装置**（本批 P1，
b61-plan §0 行 19 推迟理由「需要可复现的耗时基准装置，超出功能增量性质，单独排批」）；
与 b61-plan §5 已完成的 T3（详情弹层复用为新增入口）**同名不同物**。本批一律用 P1/P2/P3。

## §1 背景（盘上实测事实，非转述）

- `HEAD` = `53256e938e2363b27e2beb172e31a1f7cd4bd246` = `origin/main`（AHEAD/BEHIND = 0/0），
  B62 开工前工作树干净。B61 的 14 路径已单提交推送（用户当轮授权；subject 引 b61cov @22:35:45）。
- 门禁基线（b61cov PASS @2026-12-05 22:35:45，summary sha16 `6E404DAB8291F9DF`）：
  desktop **1515** / core_data **363** / core_db **177** / core_domain **94**；四 analyze 逐字 `No issues found!`；
  `VIOLATIONS=0`；`ANDROID_GATE=PASS`。
- 保存路径：`PlanItemRepository.create(date:, title:, detail:)`（`packages\core_data\lib\src\repositories.dart:355`，
  b61-plan §1 实测指针）；新增模式弹层 = `apps\desktop\lib\src\mobile\mobile_entry_detail_sheet.dart`（B61 双模式）；
  `mobile_data.dart` 仅 providers（mobileTodayEntriesProvider :27 / mobileHistoryEntriesProvider :89 /
  mobileHabitsProvider :101 / mobileActiveHabitsProvider :112），**无保存逻辑**。
- 现有含 Stopwatch/elapsed 的测试先例：`apps\desktop\test\b14_tab_scale_test.dart`、`font_bundle_test.dart`、
  `task55_marquee_line_test.dart`；**无专用性能基准装置**。
- 设备：adb 仅 `emulator-5554`（AVD `actlogB57` / API 36 / **x86_64**）；无 arm64 真机/镜像。
- arm64 复跑装置已就绪：`reports\b57-android-gate.ps1` + `reports\b61-android\b61_device_accept.py`（23,024 B 底本）
  + `reports\b61-android\run_b61_gate.ps1`；换 arm64 包即可复跑。
- **台账真源位置**（task51-gate.ps1:1217-1218 盘上回读）：主 handoff / progress 在
  `.superpowers\sdd\2026-11-07-b1-flutter-implementation\handoff.md`（827,923 B）与同目录 `progress.md`（430,774 B /
  sha16 `A1937C3692888ADE`）；**不在 docs\**。批次交接（handoff-b61 等）在 `docs\`。
- labelText 项定义出处：`docs\handoff-b60-20261205.md`（B60 遗留⑤）。P2 开工前控制器须读该文件提取具体裁决点，
  不得凭摘要写派工书（坑 100）。
- 唯一可分发包锚点：`release\actlog-Setup-1.2.15_20261204-124550.exe`（23,077,075 B / sha16 `7A953D5D1194CDC1`），
  `release\` 顶层 exe = 1。本批不动。

## §2 目标

1. **P1**：新增模式保存耗时的**可复现基准装置** —— bench 测试 + 一键 runner + 好/坏样本鉴别力证据 + 两次跑批记录。
2. **P2**：搜索框 `labelText` **独立纯视觉批** —— 实现 + 前后对照帧证据 + 用户肉眼裁决；裁决不通过则回退。
3. **P3**：arm64 真机门禁闭合 —— 用户供硬件后，arm64 包装机复跑 `b57-android-gate` + `b61_device_accept`，落证据。

## §3 非目标（本批明确不做）

- 不改 `packages\**`、不改 DB schema、不新增依赖。P1 默认**零生产代码改动**（测试侧装置）；
  若确需测试可见 seam，仅限派工书声明的最小改动并由控制器复核裁决。
- P2 不与功能批混批；搜索框**行为零变化**（只动视觉文案/呈现），既有断言不删改。
- P1 **不设机器相关的性能硬阈值进 task51 门禁**（避免 flake）；基线数字只作证据记录，sanity 上限仅防挂死。
- 不出包 / 不抬版本 / 不站内替换 / 无 Release / 无 tag（R3，须用户当轮授权）。
- worker 零 git 写操作；控制器 git 写同样须用户当轮授权（§8 B15⑤）。
- 不做 B58 遗留「中文缺字」「加载前断连 flake」的根治（另立批）。

## §4 写集与派工契约

| 角色 | 可写范围 |
|---|---|
| W1（P1） | `apps\desktop\test\b62_*.dart`（新增）、`reports\b62-w1\**`、`reports\b62-perf\**`；生产代码默认零改动（seam 例外仅 `mobile_entry_detail_sheet.dart`，须在报告显式声明） |
| W2（P2） | `apps\desktop\lib\src\mobile\mobile_records_tab.dart`（仅搜索框视觉）、`mobile_strings.dart`（只追加）、`apps\desktop\test\b62_*.dart`、`reports\b62-w2\**` |
| W3（P3） | `reports\b62-android\**`（证据）+ 设备操作；产品代码零改动（换包复跑） |
| 控制器 | `docs\**`、`reports\**`（除各 worker 目录）、`AGENTS.md`（台账行）、`.superpowers\sdd\2026-11-07-b1-flutter-implementation\progress.md`（追加条目）、`reports\task51-gate.ps1`（**只加白名单行**） |

W1/W2 写集在 `apps\desktop\test\b62_*.dart` 重叠 ⇒ 按 R8「重叠则串行」，**同一时间只派 1 个 worker**。
P3 依赖用户硬件，挂起等供。

派工契约（R8）：worker 必须显式指定模型
`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` 与 `effort=max`。
派工书是唯一实现契约，比本文件正文优先：P1 = `docs\b62-w1-brief.md`；P2/P3 派工书在对应棒开工前落盘。

## §5 棒次

- [x] P1 性能基准装置（W1，派工书 `docs\b62-w1-brief.md`）：bench 测试（好样本 N≥20 轮）+ 坏样本鉴别力测试
      （测试侧注入延迟）+ `reports\b62-perf\run_b62_perf.ps1` 一键 runner + 两次跑批记录（median/p95/max + 环境指纹）；
      worker 自验 analyze / desktop 全量 / 三包不变；控制器复核 + 独立复跑 task51 门禁
      （`-ExpectDesktopTests 1515+N`，N 盘上回读；不带 `-WithAndroid`，Android 零改动沿用 B61 证据）。
- [x] P2 纯视觉 labelText 批（W2，P1 闭合后写派工书）：先读 `docs\handoff-b60-20261205.md` 提取裁决点 →
      实现 → 模拟器前后对照帧取证 → **用户肉眼裁决** → 保留或回退。裁决前不打勾。
      **【控制器裁决注记 · B62 · 2026-12-06】**用户 08:46 裁决「保留标签改动」⇒ 保留不回退；官方门禁复跑 PASS 后打勾。
      门禁摘要新三元组 = 3,540 B / sha16 `29E223940FB5B66C` / RUN_AT 2026-12-06 09:01:50（≠ P1 基准 3,268 B / `3681695D8D24CBFF` / 2026-12-05 23:47:11）：
      `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / 无 FAIL_ITEM；DESKTOP_TESTS=1523（ATTEMPTS=1、RETRY=NONE）、三包 363/177/94、
      四包 analyze VERBATIM、VIOLATIONS=0 / OUT_OF_SET=0 / PS1_ASCII_VIOLATIONS=0、SITE 全 PASS（唯一分发包 sha16 `7A953D5D1194CDC1` 不变）、
      ANDROID_GATE=SKIP（本轮 Android 零改动，沿用 B61 证据）。W2 两处 brief 偏离接受为等价/更强判据：
      ① Flutter 3.47.9 `maintainHintSize` 默认 true ⇒ 改断「hint 存在 + 最近 FadeTransition.opacity==0.0」；
      ② 框架 `showHint = isEmpty && !_hasInlineLabel` ⇒ 非空态 hint 本就隐藏，按实测断言；探针证据 `reports\b62-w2\probe.log` + `b62_probe_test.dart.txt`。
      W2b test-only 修（b44 午夜 span 断言，期望公式 max(1,min(15,m))）已折进本次门禁，core_data 仍 363。
      证据：`reports\b62-w2\w2-report.md`（13,237 B / `D5CA0E15E803BEC6`）、`reports\b62-w2b\w2b-report.md`（7,343 B / `2585473C6FAAEED7`）、6 张前后对照帧用户已目视确认。
- [x] P3 arm64 真机闭合（W3，挂起等用户硬件）：`flutter build apk --target-platform android-arm64` →
      真机安装 → 复跑 `b57-android-gate` + `b61_device_accept` → 落证据。无硬件如实记未做。
      **【控制器注记 · 2026-12-06】**用户指令「研究本机装安卓虚拟机并直接安装调试」⇒ 不再被动等真机。
      研究结论见 `docs\b62-p3-vm-feasibility.md`：纯 arm64 虚拟机在 x86_64 主机无跨架构硬件加速（TCG 纯翻译，不可用）；
      改走本机 x86_64 模拟器 + ARM 翻译桥（实测 `ro.dalvik.vm.native.bridge=libndk_translation.so`、abilist 含 arm64-v8a）安装运行 arm64 包。
      该路径偏离判据 7「arm64 真机」：证据标注 emulator+bridge。
      **【用户裁决 · 2026-12-06 · 问卷 ask_9092225ec119201bfaea3f05 · D1=(a)】**按「模拟器装置证据＋用户真机手动确认」合并口径闭合 P3：
      ① release 纯 arm64 分包（`--split-per-abi`，40,672,481 B / sha16 `294273490835CE83`）plain install 正确选 arm64-v8a，
      b57 门禁 J1–J5 全 PASS（J6 SKIPPED；J5 written=1 readback=1796523727826768 match=true）；
      ② b61 release 验收 11/13（2 条 DB 判据因 release 包不可 run-as 红，属包形态限制非产品缺陷，DB 功能性由 b57 J5 承担）；
      ③ debug 纯 arm64 分包（117,381,784 B / sha16 `B5F51BBB7FF830B8`）b61 两轮确定性 6/8（T2/T3 为计时 artifact，非产品缺陷）；
      ④ 用户绕过 adb 自行真机装机并口述确认「可以添加待办」（用户侧真机证据，口述非装置证据，如实标注）。
      装置证据全部来自 x86_64 模拟器 + ndk_translation，不外推真机性能。verdict 与证据见 `reports\b62-android\`（本地，reports/ gitignore 不入库）。
- [x] P4 收口：`docs\handoff-b62-*.md`（自包含全文）、本文件复选框全打勾、`AGENTS.md` §7 插入 B62 行、
      `.superpowers\sdd\...\progress.md` 追加条目；git commit+push 须用户当轮授权
      （**B61-push 台账编辑随 B62 批提交**，不另做 ledger commit）。
      **【控制器注记 · 2026-12-06】**用户 D1=(a) 已给当轮 commit+push 授权；收口产物＝`docs\handoff-b62-20261206.md`＋AGENTS §7 B62 行＋活体 progress.md ㉕ 条。
      本批提交 sha 以盘上 `git log` 与活体 progress.md 收口条为准（本文件随批提交，不含自身 sha）。

## §6 验收判据（硬）

1. 四包 `flutter analyze` 逐字 `No issues found!`，不许关键词计数代替。
2. desktop 全量 = `1515 + 本轮新增例数`（精确等值，`-ExpectDesktopTests` 显式传当轮实测值；
   脚本内建 `$baseline=596`/`1401` 陈旧，其 DELTA 输出非本批增量）；三包 363/177/94 一字不变。
3. `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`；新增 `.ps1` 纯 ASCII + CRLF + 无 BOM；
   Dart 源 LF、无 BOM、`print(` 计数 0。
4. **P1 鉴别力（R5）**：坏样本（测试侧注入延迟）在同一装置下 p95 显著高于好样本，数字落盘可复跑；
   0 命中 ≠ 装置生效。好样本两次跑批记录齐全（median/p95/max + 环境指纹）。
5. **P1 可复现**：runner 一键复跑（镜像进程内、残留进程检查、test_cache `Rename-Item` 挪走）；
   结果写 `reports\b62-perf\` 文件，不只留控制台。
6. **P2 零行为变化**：既有移动端测试断言不删改；前后对照帧证据落盘；最终保留须用户肉眼裁决。**【控制器裁决注记 · B62 · 2026-12-05】**本条「断言不删改」有一处授权例外（依据 `docs\b62-w2-brief.md` §3，派工书优先于计划正文）：`b60_mobile_records_test.dart` 第三例「标签零视觉变化：hint 仍显示，页面没有可见的『搜索记录』文本」（裁决时点 @264-284，编辑后行号会漂移、以测试名为准）及文件头注释 @7-9 外科手术式更新为 P2 新视觉契约（空态：标签可见 / hint 隐藏）；其余 12 例与 b59/b61 全部断言一字不动；语义测试 @236-262 预期仍过，若红 ⇒ 停工报告不得删改。用户肉眼否决 ⇒ 代码 + 该测试 + 头注释一并回退。写集扩展见 brief §2。
7. **P3**：arm64 真机 `ANDROID_GATE=PASS` + 设备验收判据逐项 PASS；无硬件则如实记未做，不虚报。
8. `release\` 顶层 exe 计数 = 1，唯一可分发包 sha16 `7A953D5D1194CDC1` 不变（R3）。
9. 门禁成败只认 `summary.txt` 的 `GATE_VERDICT`/`GATE_FAILURES`/`FAIL_ITEM`，不认退出码；
   新旧摘要靠 mtime + 长度 + sha16 三元组辨别。

## §7 风险与已知坑

- **FakeAsync 陷阱**：`testWidgets` 默认假异步，Stopwatch/计时不反映真实耗时 ⇒ 真实计时须用
  `binding.runAsync()` 或普通 `test()` + 真实异步夹具；worker 必须先读 `b14_tab_scale_test.dart` 等先例确认本项目做法。
- widget 测试计时含框架 pump 开销 ⇒ 基准口径必须写明测量边界（含什么/不含什么），只做同机相对基准，
  不做跨机绝对结论；不设机器相关硬阈值（flake 源），sanity 上限宽松防挂死。
- 内联 `Move-Item` 被本机硬安全策略拦（坑 58③）⇒ 挪缓存写进 `.ps1`（`Rename-Item` + `Join-Path` 形态，
  B61/b61cov 两次实测成功）；R4 不删文件，test_cache 历代副本只改名。
- compact 报告器 `\r` 覆盖 ⇒ 用例数取末尾最大 `+N`；后台长命令输出不接管道（坑 136）。
- F 盘余量约 13.7 GB 且持续下降；跑全量前必须先挪 `apps\desktop\build\test_cache\build`（OS Error 183）。
- 台账值一律盘上回读（坑 100）；活体 progress.md 行尾以当轮实测为准，CRLF 文件 `edit` 工具静默失配（坑 81）
  ⇒ 用 .NET 字节级追加；handoff-b61 / AGENTS.md 是 LF 可用 edit。
- AGENTS.md 存在重复坑编号 139–143 两套（行 482–486 vs RELAY-PORT 块行 650–654）⇒ 引用须带行号或批次消歧。
- 设备是单资源：worker 设备动作与控制器验收串行；P1 纯桌面测试层，不动设备。
- P3 硬件依赖：x86_64 主机无法高效跑 arm64 模拟器镜像 ⇒ 须用户真机；脚本已就绪，换包即可复跑。
- 门禁跑前查 dart/dartaotruntime/flutter/flutter_tester 残留进程；镜像必须进程内设置。

## §8 收口动作（控制器）

1. 独立复跑 analyze + 桌面/三包全量 + `reports\task51-gate.ps1 -ExpectDesktopTests <1515+N>`
   （P1 不带 `-WithAndroid`；白名单行由控制器在复跑前追加，只加行不改阈值/搬缓存逻辑）。
2. P2 帧证据 + 用户裁决记录；P3 设备证据（或如实记挂起）。
3. 写 `docs\handoff-b62-*.md`（自包含全文，盘上回读数字）。
4. 本文件复选框全打勾（等长替换 `- [ ] ` → `- [x] `）；`AGENTS.md` §7 插入 B62 行（字节级备份 + sha16 + 行首锚断言）。
5. `.superpowers\sdd\2026-11-07-b1-flutter-implementation\progress.md` 追加 B62 条目（.NET 字节级，行尾随原文件）。
6. git 写操作仅当用户当轮明确授权；B61-push 台账编辑（handoff-b61 §12 + progress 条目 + b62 docs）随 B62 批提交。