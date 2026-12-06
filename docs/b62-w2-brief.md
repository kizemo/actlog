# B62-W2 派工书 · 记录页搜索框 labelText 纯视觉批（P2）

> 本文件是 W2 的**唯一实现契约**，比 `docs\b62-plan.md` 正文优先（plan §4 行 81 明文）。
> 规范真源：`F:\soft\00selfmade\practilog\AGENTS.md` —— **动手前完整读**（§2 铁律 R1–R9、§5 坑速查、§7 状态快照）。
> 仓库根：`F:\soft\00selfmade\practilog`。开工时 HEAD 应为 `53256e938e2363b27e2beb172e31a1f7cd4bd246`（盘上核实）。
> 模型契约（R8，由派工方保证）：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + `effort=max`。
> 派工时机：P1 官方门禁 PASS 之后（控制器保证串行，同一时间只有 1 个 worker）。

## §1 任务定义

给移动端记录页搜索框加 **`labelText`（可见浮起标签）**，属**纯视觉批**：

- 背景：B60 T2 选择了「零视觉变化」方案（只挂 `Semantics(label:)`，不动 `labelText`），
  把「是否改为 labelText」留给用户肉眼裁决（`docs\handoff-b60-20261205.md` §5.1 行 82、§9.2 行 219）。
  本批就是把这个遗留观感项**做出来、取证、交用户裁决**；裁决保留或回退都由用户定，**裁决前不打勾**。
- **行为零变化**：搜索过滤、清除按钮、`onChanged`、键盘可达性、列表渲染全部不动；只动视觉呈现。
- 视觉契约（`labelText` 的 Flutter 标准行为，即用户要裁决的观感）：
  - **未聚焦且空**：标签「搜索记录」显示在框内（原 hint 位置），hint「搜索标题或备注」**隐藏**；
  - **聚焦或非空**：标签浮起到框上方，hint 显示在框内。
- 复用 B60 既有文案 getter `mobileRecordsSearchLabel`（`mobile_strings.dart` 行 115，zh=搜索记录 / en=Search records），
  **`mobile_strings.dart` 预期零改动**（写集里保留它只是备用，若确需追加须在报告显式声明理由）。

## §2 写集（唯一可写范围，越界即 VIOLATIONS）

1. `apps\desktop\lib\src\mobile\mobile_records_tab.dart` —— **仅搜索框视觉**（§3 第 1 条的一行）。
2. `apps\desktop\lib\src\mobile\mobile_strings.dart` —— 只追加（预期零改动）。
3. `apps\desktop\test\b62_*.dart` —— 新增测试文件（§3 第 4 条）。
4. `apps\desktop\test\b60_mobile_records_test.dart` —— **外科手术式例外授权（控制器裁决，见 §3 第 3 条）**：
   只许改第三例「标签零视觉变化」（行 264–284）与文件头注释行 7–9；**其余 12 例一字不动**。
   此例外是本派工书对 plan §4 行 72 写集的显式扩展（派工书优先）。
5. `reports\b62-w2\**` —— 全部证据、日志、runner、报告。

**禁写**：`packages\**`、其余 `apps\desktop\lib\**`、`pubspec.yaml`、`AGENTS.md`、`docs\**`、
`.superpowers\**`、`reports\task51-gate.ps1`、其他 `reports\**` 子目录、`release\**`、任何 git 写操作。

开工时预期已存在的脏路径（控制器属权，勿动勿提交）：` M docs/handoff-b61-20261205.md`、
`?? apps/desktop/test/b62_save_latency_bench_test.dart`、`?? docs/b62-plan.md`、`?? docs/b62-w1-brief.md`、`?? docs/b62-w2-brief.md`。

## §3 实现要求

1. **一行改动**：`mobile_records_tab.dart` 行 140 `InputDecoration(` 内、行 141 `hintText:` **之前**插入
   `labelText: t.mobileRecordsSearchLabel,`。行 134–135 的 `Semantics(label: t.mobileRecordsSearchLabel)` 包装
   **保留不动**（B60 语义判据靠它）。`hintText` 保留（聚焦/非空态仍要显示）。其余一律不动。
2. **零行为变化自查**：`onChanged`、清除按钮 `onPressed`、`textInputAction`、key、过滤逻辑逐字不变；
   diff 里除第 1 条一行外不得出现该文件其他改动。
3. **B60 视觉锁测试冲突裁决（控制器判断，本派工书生效）**：
   `b60_mobile_records_test.dart` 行 264–284 第三例断言「`find.text('搜索记录')` findsNothing（行 273）+
   `find.text('搜索标题或备注')` findsOneWidget（行 275）」锁的是 B60 零视觉方案；加 `labelText` 后
   空态标签可见、hint 隐藏，这两条**必然红**，与 plan §6 判据 6「既有断言不删改」冲突。裁决如下：
   - 授权 W2 **只更新这一例**为 P2 新视觉契约：空态断言改为「`find.text('搜索记录')` findsOneWidget +
     `find.text('搜索标题或备注')` findsNothing」；行 277–283「搜索框仍在列表内」的 descendant 断言**保留**；
     测试名同步改为反映新契约（如「标签视觉契约：空态标签可见、hint 隐藏」）。
   - 文件头注释行 7–9 的「视觉零变化（hint 仍在、页面上没有可见的标签文案）」描述同步改为 P2 契约，
     并注明「B62 控制器裁决更新，用户否决则随代码一并回退」。
   - **其余 12 例一字不删改**：字符串 getter 测试（行 216–234）、语义测试（行 236–262，
     `node.label` contains 搜索记录 + isNot hint，预期仍过；**若红 ⇒ 停工报告控制器，不得删改该测试**）、
     T3/T4 全部、b59/b61 全部测试。
   - 用户否决观感 ⇒ 代码一行 + 本例测试 + 头注释**一并回退**（回退由后续棒执行，本批不做）。
4. **新增测试文件** `apps\desktop\test\b62_mobile_records_label_test.dart`（≤500 行，LF、无 BOM、`print(` 计数 0）：
   - labelText 接线：zh 环境空态可见文本「搜索记录」、en 环境「Search records」（用 `AppLocalizations.forLanguage` 先例）；
   - 空态（未聚焦）：标签可见、hint 隐藏；
   - 聚焦空态：标签浮起（框上方）、hint 显示框内；
   - 非空态：标签浮起、hint 可见、清除按钮出现且点击后回到空态契约；
   - 行为回归：输入关键词仍过滤列表（沿用 b59/b60 的 enterText 行为断言先例）。
   - 夹具沿用 `b60_mobile_records_test.dart` 的 `_Harness.create / _pumpHome / _settle / _openRecords` **模式**
     （私有符号不可跨文件 import，按先例自建同款夹具；在库测试先例见 `b61_mobile_features_test.dart`）。
   - 新文件例数记为 **M**（盘上回读实测值，写进报告）。
5. **红绿鉴别力（R5，先证明能看见坏样本）**：临时去掉第 1 条那行 `labelText` ⇒ 跑
   `b62_mobile_records_label_test.dart` + 更新后的 b60 第三例 ⇒ **必须红**（日志落 `reports\b62-w2\red-no-label.log`）；
   恢复该行 ⇒ 同两组测试**必须绿**（`reports\b62-w2\green-with-label.log`）。临时改动在写集内、必须恢复并在报告记录。

## §4 自验（worker 自跑；不替代控制器官方门禁）

阅读顺序：`AGENTS.md` → 本派工书 → `docs\b62-plan.md` §4/§5/§6 → `docs\handoff-b60-20261205.md` §5.1/§5.3/§8/§9.2
→ `reports\b62-w1\run_checks.ps1`（runner 模板）→ `b60_mobile_records_test.dart`（夹具先例）→ 目标源文件。

1. **静态**：四包 `flutter analyze` 逐字 `No issues found!`（不许关键词计数代替）；
   Dart 源 LF、无 BOM、`print(` 计数 0；新增 `.ps1` 纯 ASCII + CRLF + 无 BOM。
2. **测试计数（精确等值）**：desktop 全量 = **1517 + M**（1517 是 P1 闭合后盘上实测基线；更新 b60 一例不增减例数）；
   三包 core_data **363** / core_db **177** / core_domain **94** 一字不变。
   compact 报告器 `\r` 覆盖 ⇒ 例数取日志末尾最大 `+N`（坑 136/100）。
3. **一键 runner** `reports\b62-w2\run_checks.ps1`（镜像 W1 模板）：镜像进程内设置
   （`PUB_HOSTED_URL=https://pub.flutter-io.cn`、`FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`）；
   跑前查 dart/dartaotruntime/dartvm/flutter/flutter_tester 残留进程；
   每次全量前把 `apps\desktop\build\test_cache\build` 用 **Rename-Item 写进 .ps1** 挪走
   （后缀 `build.b62w2_<stamp>`；内联 Move-Item 被本机安全策略拦，坑 58③；R4 只改名不删）；
   结果写文件不只留控制台；后台长命令输出不接管道。
4. **设备取证序列（emulator-5554，单资源串行；adb 顶层平铺调用，长命令 Start-Process 重定向）**：
   1. **构建前留档改前 APK**（坑：Gradle 会覆盖 `app-debug.apk`，handoff-b60 §8.5）：
      `Copy-Item` 当前 `apps\desktop\build\app\outputs\flutter-apk\app-debug.apk`（B61 态，预期 232,440,551 B，
      盘上核实并记 sha256）到 `reports\b62-w2\apk-before\app-debug-b61.apk`。Copy 不算删除（R4 合规）。
   2. 装 before 包（`adb install -r`），取 **3 态对照帧**（PNG + uiautomator XML）落 `reports\b62-w2\frames-before\`：
      S1 未聚焦空态（进记录页，不点搜索框，确保键盘收起）/ S2 聚焦空态（点搜索框，键盘弹起）/ S3 非空态
      （`adb shell input text 'alpha'`，ASCII 查询）。取帧用 `adb shell screencap -p /sdcard/…` + `adb pull`
      （设备帧缓冲，不受 Windows 桌面影响）；XML 用 `uiautomator dump` + pull，**判读前看 mtime**（坑 §8.7）。
   3. `flutter build apk --debug`（镜像进程内；F 盘余量约 13 GB 且持续下降，构建前查余量）。
   4. 装 after 包，同 3 态取帧落 `reports\b62-w2\frames-after\`（同设备同视口同数据态；**此时不得播种**）。
   5. **帧取完再跑设备验收**（播种 120 行会污染对照帧）：
      `python reports\b60-android\b60_device_accept.py --apk <新apk> --out-dir reports\b62-w2\device-final`
      ⇒ C1/C2/C3 全 PASS、exit 0。先跑两个 `--selftest` 离线复核（handoff-b60 §5.1 行 94–95 命令照抄）。
   6. **C1 通道风险**：B60 实测 `Semantics(label:)` 走 hint 通道（`hint="搜索记录\n搜索标题或备注"`）；
      加 labelText 后通道分布可能变化。C1 判据通道无关（content-desc 或 hint 命中「搜索记录」均可），
      **必须实测复跑证明仍 PASS**；若红 ⇒ **停工报告控制器，不得弱化判据**。
      坐标解析 bounds 是 `[x1,y1][x2,y2]` 双括号；tap 前打 TAP SKIPPED 防静默；查库用主键 id；
      首启等 `database.selfcheck=OK`（handoff-b60 §8 全部 8 条照单执行）。
5. **报告** `reports\b62-w2\w2-report.md`（自包含）：改动 diff 摘要、M 值与四组计数实测、红绿日志路径、
   前后帧路径与目视描述、设备验收退出码、APK 留档 sha256、已验证/推断/未验证三分、零 git 写声明。
   凡进报告的具体值一律盘上回读（坑 100）。

## §5 禁止动作

- 零 git 写操作（add/commit/push/tag/stash/checkout 一律不做，§8 B15⑤）。
- 不出包 / 不抬版本 / 不站内替换 / 无 Release / 无 tag（R3；`release\` 顶层 exe 计数=1、
  sha16 `7A953D5D1194CDC1` 不变）。`flutter build apk --debug` 是取证用调试包，不属分发。
- 不删任何文件（R4，一律改名归档）。
- 不改门禁阈值/白名单/搬缓存逻辑；**不跑官方 `reports\task51-gate.ps1`**（控制器在用户裁决后复跑）。
- 不动设备之外的并行资源；设备动作串行；不与控制器门禁同时跑测试（开工前查残留进程）。
- 不弱化任何既有判据；语义测试若红 ⇒ 停工报告，不删改。

## §6 验收判据（控制器复核 + 用户裁决）

1. 写集越界 = 0（官方门禁 `VIOLATIONS=0 / OUT_OF_SET=0`，控制器复跑时判）。
2. 四 analyze 逐字；desktop = 1517+M 精确等值；三包 363/177/94 不变。
3. 红绿鉴别力两份日志齐全且方向正确（去 labelText 红、恢复绿）。
4. 前后 3 态对照帧齐全（6 PNG + 6 XML）；设备验收 C1/C2/C3 全 PASS exit 0。
5. b60 其余 12 例 + b59/b61 全部断言未被删改（控制器 diff 逐行核）。
6. **最终保留须用户肉眼裁决**（对照帧 + 模拟器实机观感）；裁决前 plan §5 P2 复选框不打勾。
7. 用户裁决后控制器复跑官方门禁（`-ExpectDesktopTests 1517+M`；是否带 `-WithAndroid` 新包 label b62 由控制器裁量）。

## §7 已知坑（照单执行）

- handoff-b60 §8 全部 8 条：hint 通道 / bounds 双括号 / adb 顶层平铺 / 设备单资源串行 /
  改前 APK 构建前留档 / 查库主键 id / dump 看 mtime / 首启等 selfcheck=OK。
- 坑 100：台账/报告具体值一律盘上回读，禁凭记忆或摘要落笔。
- 坑 81：CRLF 文件用 `edit` 工具会静默失配 ⇒ Dart 源是 LF 可用 edit；`.ps1` 是 CRLF 用 .NET 字节级操作。
- 坑 58③：挪 test_cache 必须写进 `.ps1` 用 Rename-Item（内联 Move-Item 被安全策略拦）。
- 坑 136：后台长命令输出不接管道；compact 例数取末尾最大 `+N`。
- `testWidgets` 默认 FakeAsync：本批无计时判据，不受影响；但 pump 后断言浮起标签位置须用
  `tester.pumpAndSettle()` 等动画完成（labelText 浮起有过渡动画）。
- F 盘余量约 13 GB 且持续下降；APK 约 232 MB + 留档副本，构建前查余量。
