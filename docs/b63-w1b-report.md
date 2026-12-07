# B63 W1b 修复报告：移动端「今天」图形化时间轴三缺陷

- 批次：B63 / W1b（在 W1 未提交产物之上修复，不重做 W1）
- 派工书：`docs/b63-w1b-brief.md`
- 仓库根：`F:\soft\00selfmade\practilog`（win32 / pwsh 7.7.0）
- 平台：本机无真机，本轮**未**构建 apk、未跑设备装置、未跑 `task51-gate.ps1`

## 0. 结论

| 缺陷 | 根因（派工书已坐实） | 修法 | 判别测试 |
|---|---|---|---|
| ① 滚不到 21:00 以后 / 看不全 06:00–24:00 | 同向嵌套滚动 + 高度预算裁剪（内层 `SingleChildScrollView` + `SizedBox(height: budget≤560)` 在 `RefreshIndicator` 的外层滚动里） | 去掉内层滚动与高度预算，时间轴按自然整日高度铺进外层页面滚动；`_jumpToNow` 整体移除 | `整页滚动可达全天末尾（W1b 缺陷①）` |
| ② 整点刻度文字换行 | `_MobileAxis` 的 `Text` 无 `maxLines` / `softWrap` / 缩放；轴线栏可用宽 34px，200% 字号下 "HH:mm" 折成 5 个行盒 | 轴线栏 40 → 44，刻度外包 `FittedBox(fit: BoxFit.scaleDown)` + `maxLines: 1` + `softWrap: false` | `整点刻度单行（W1b 缺陷②）` |
| ③ 每小时缺「四分块」竖线 | 竖线**本来就在画**（`_MobileGridPainter` 画 col 1/2/3），但 `quarter` 的 alpha 0.22 / 线宽 0.7 太淡，肉眼不可见 | 只强化既有竖线：alpha 0.46、线宽 1.0；整点线 0.55 / 1.0 保持更强，层级不倒挂 | `一刻钟竖线可见（W1b 缺陷③）`（3 个 test） |

三个缺陷都按 R5「先复现后修」取证：判别断言在旧结构下**红**，修后同断言**绿**，两次真实运行输出见 §2–§4。

窗口常量未动：`kGridStartHour=6` / `kGridEndHour=24` / `layout.totalHeight=792` 原样保留。

## 1. 写集与磁盘事实

### 1.1 本会话实际改动（全部在允许写集内）

| 文件 | 状态 | 磁盘尺寸（回读） |
|---|---|---|
| `apps/desktop/lib/src/mobile/mobile_timeline.dart` | 改（W1 新建的 untracked 文件之上） | 843 行（换行符计）/ 29 387 B / CR=0（纯 LF） |
| `apps/desktop/test/b63_mobile_timeline_test.dart` | 改（同属 W1 untracked） | 520 行（换行符计）/ 19 711 B / CR=0（纯 LF） |
| `docs/b63-w1b-report.md` | 新增（本文件） | — |

未触碰：`mobile_timeline_rules.dart`、`slot_state.dart`、`slot_layout.dart`、`mobile_home.dart`、底栏 / `kMobileTabIds`、b58 探针、`reports/b57-android-gate.ps1`、`reports/b60_device_accept.py`、`reports/b61_device_accept.py`。

### 1.2 `git status --porcelain`（整盘，含 W1 未提交产物）

```
 M apps/desktop/lib/src/mobile/mobile_strings.dart
 M apps/desktop/lib/src/mobile/mobile_today_tab.dart
 M apps/desktop/test/b59_mobile_records_test.dart
?? apps/desktop/lib/src/mobile/mobile_timeline.dart
?? apps/desktop/lib/src/mobile/mobile_timeline_rules.dart
?? apps/desktop/test/b63_mobile_timeline_test.dart
?? docs/b63-w1-brief.md
?? docs/b63-w1-device-verify.md
?? docs/b63-w1-report.md
?? docs/b63-w1b-brief.md
```

归属拆分（重要，避免把 W1 的账记到 W1b 头上）：

- **属 W1b（本会话）**：`apps/desktop/lib/src/mobile/mobile_timeline.dart`、`apps/desktop/test/b63_mobile_timeline_test.dart`（两者均为 W1 新建的 untracked 文件，本会话在其上修改）、`docs/b63-w1b-report.md`（新增）。
- **属 W1（本会话未触碰）**：`mobile_strings.dart`、`mobile_today_tab.dart`、`b59_mobile_records_test.dart`、`mobile_timeline_rules.dart`、`docs/b63-w1-brief.md`、`docs/b63-w1-device-verify.md`、`docs/b63-w1-report.md`。

### 1.3 diffstat 的局限

`git diff --stat` 只覆盖**已跟踪**文件，即 W1 的三个：

```
 apps/desktop/lib/src/mobile/mobile_strings.dart   | 49 +++++++++++++++++++++++
 apps/desktop/lib/src/mobile/mobile_today_tab.dart | 17 ++++++--
 apps/desktop/test/b59_mobile_records_test.dart    |  5 +++
 3 files changed, 68 insertions(+), 3 deletions(-)
```

W1b 改的两个文件在 git 眼里仍是一个 untracked 新文件，`git diff` 看不到其中「修了什么」的增量（需要 `git add -N` 才能进 diff，本轮禁止 git 写操作）。所以本报告的改动口径一律用**盘上回读的行数 / 字节数 + 源码锚点**，不用 diffstat 推算。

## 2. 缺陷①：21:00 之后滚不到

### 2.1 根因（与派工书一致，此处只留证据锚点）

旧结构是**同向嵌套滚动**：

- 外层：`mobile_today_tab.dart` 的页面级 `SingleChildScrollView` + `RefreshIndicator`；
- 内层：`MobileDayTimeline` 自带 `SingleChildScrollView(physics: ClampingScrollPhysics)`，外面再套 `SizedBox(height: viewportHeight)`，`viewportHeight = min(totalHeight, clamp(330, 260, 560))`；
- `initState` 里的 `_jumpToNow` 把内层视口滚到「现在」附近。

结果：整日 792px 的网格被裁进一个 ≤560px 的内层视口，且该视口初始停在「现在」。用户在外层页面里怎么拖都拖不到内层末尾，21:00–24:00 就此不可达。

### 2.2 修法（派工书推荐方案 a）

`apps/desktop/lib/src/mobile/mobile_timeline.dart`：

- `MobileDayTimeline` 由 `StatefulWidget` 改为 `StatelessWidget`（`:86`），删除 `_MobileDayTimelineState`、`_scroll`、`_painted`、`initState`、`dispose`、`_jumpToNow`、`viewportHeight` 字段与构造参数。
- `build` 变成 `SizedBox(key: 'mobile-timeline', height: layout.totalHeight)`（`:123`）+ `LayoutBuilder`（只量宽）+ `Row`（轴线 `_kAxisWidth` + 网格 `SizedBox(height: layout.totalHeight)`，`:137`）。**没有内层 `SingleChildScrollView`。**
- 删除 `_kViewportMin` / `_kViewportMax` / `_kViewportScreenRatio` 三个常量。
- `MobileTimelineSection` 构造收窄为 `const MobileTimelineSection({super.key, this.clock})`（`:376`），删掉 `viewportHeight` 透传。`mobile_today_tab.dart:90` 是 `const MobileTimelineSection()`（无参调用），故不受影响，**该文件本轮未改**。

**为什么删 `_jumpToNow` 而不是改成 `Scrollable.ensureVisible`**：整页统一滚动后，进「今天」tab 自动滚到「现在」会把页标题、统计条顶出屏幕——这是比「看不到 21 点」更差的体验。删掉后 `MobileDayTimeline` 不再持有 `ScrollController`，顺带消除了 dispose 期的悬空回调风险。

**为什么删 `viewportHeight` 参数而不是留成无操作参数**：静默无效参数是给下一个人埋的陷阱。

### 2.3 bad-red（旧结构，判别断言必须红）

`apps/desktop/build/w1b-red-04.log`：

```
Expected: exactly one matching candidate
  Actual: _HitTestableWidgetFinder:<Found 0 widgets with key [<'mobile-timeline-slot-1425'>]>
```

```
00:07 +10 -1: 整页滚动可达全天末尾（W1b 缺陷①） 时间轴不再自带滚动/裁剪，整页滚动可命中 23:45 最后一格 [E]
00:07 +10 -2: Some tests failed.
```

判别点是**可见性**（`hitTestable`）而不是存在性：`-1425` 这一格在旧实现里明明存在于树中（`findsOneWidget` 会绿），只是被内层视口裁掉、不可命中——这正是坑㉗要防的假绿。

### 2.4 good-green（修后同断言）

`apps/desktop/build/w1b-green-02.log`：

```
00:07 +11: 整页滚动可达全天末尾（W1b 缺陷①） 时间轴不再自带滚动/裁剪，整页滚动可命中 23:45 最后一格
00:07 +15: All tests passed!
```

同 group 断言链（`apps/desktop/test/b63_mobile_timeline_test.dart:344` 起）：

1. 初始 `hitTestable` findsNothing（时间轴尾部确实在屏外）；
2. 从**页面空白处** `dragFrom(Offset(400, 60), Offset(0, -200))`（`:391`）最多 8 次 → `hitTestable` findsOneWidget（`:396`）；
3. 判据 2b：再拖 `Offset(0, -400)` 到底，保证最后一格**完整**进屏，最后一格 `Rect` 在屏内、`23:00` `Rect` 在屏内；
4. 时间轴内不存在 `Scrollable`（回归守卫：不允许再长出内层滚动）；
5. `getSize(...).height == kGridHeight`（792，未被任何预算裁剪）。

**踩过的坑（已写进测试注释）**：起手点必须落在页面空白处。从时间轴上起手拖，旧实现的内层视口会自己滚到末尾，最后一格反而「可见」⇒ 假绿。另外 `tester.drag(find.byType(SingleChildScrollView))` 在旧实现命中两个（内层 + 外层），禁止按类型全局找。

## 3. 缺陷②：整点刻度文字换行

### 3.1 根因

`_MobileAxis` 的刻度 `Text` 没有 `maxLines` / `softWrap` / `FittedBox`。轴线栏宽 40 − 右内边距 6 = **34px** 可用宽；测试面 `flutter_test` 默认等宽字体每字符宽 = fontSize，200% 字号下 `"08:00"` 自然宽 110px ⇒ 折成 5 个行盒（一字一行）。

### 3.2 修法

- 轴线栏 `_kAxisWidth` 40 → 44（`:42`），并在其上做 `FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topRight)`（`:265`）包住刻度 `Text`，`Text` 同时加 `maxLines: 1`、`softWrap: false`。缩放只作用于绘制，不改变布局宽，因此不会再挤压网格。

### 3.3 bad-red

`apps/desktop/build/w1b-red-04.log`：

```
Expected: <1>
  Actual: <5>
...
  file:///F:/soft/00selfmade/practilog/apps/desktop/test/b63_mobile_timeline_test.dart line 455
The test description was: 200% 文本缩放下刻度仍是单行且不溢出
00:07 +10 -2: 整点刻度单行（W1b 缺陷②） 200% 文本缩放下刻度仍是单行且不溢出 [E]
```

### 3.4 good-green

```
00:07 +12: 整点刻度单行（W1b 缺陷②） 200% 文本缩放下刻度仍是单行且不溢出
00:07 +15: All tests passed!
```

断言（`:434` 起）：`TextScaler.linear(2)` 下 `takeException() == null`；`RenderParagraph.getBoxesForSelection(0..5).length == 1`（单行）；`Text.maxLines == 1`、`softWrap == false`；`FittedBox.fit == BoxFit.scaleDown`。

**为什么用行盒数而不是 `RenderParagraph.size`**：`FittedBox` 只缩放绘制，子 `RenderParagraph.size` 仍是自然尺寸（110px），拿 size 判「没超宽」会永远红。

## 4. 缺陷③：一刻钟竖线看不见

### 4.1 根因

`_MobileGridPainter` 本来就画了 col 1/2/3 的竖线（每行 3 条），但用的是 `alpha: 0.22`、`strokeWidth: 0.7`——在深色底上等于隐身。**不是缺线，是太淡。** 因此修法只强化既有竖线，绝不另加第二套线（否则会出现「双线重影」，而且在 2x 屏上更难看出问题）。

### 4.2 修法

`mobile_timeline.dart` 新增可测常量与辅助（`:53-56` / `:60` / `:71`）：

```dart
const double kMobileGridHourAlpha = 0.55;
const double kMobileGridHourStroke = 1;
const double kMobileGridQuarterAlpha = 0.46;
const double kMobileGridQuarterStroke = 1;

Paint mobileGridLinePaint(Color lineColor, {required bool hour});   // :60
List<double> mobileQuarterLineXPositions(double width);             // :71 → [col*width/4 for col in 1..3]
```

`_MobileGridPainter.paint`（`:289`）改成经这两个辅助画：整点 vs 一刻钟只差参数，硬编码的 0.55/1 与 0.22/0.7 全部删除（`:302-304`）。

### 4.3 bad-red（变异探针，`apps/desktop/build/w1b-mut-03.log`）

把 `kMobileGridQuarterAlpha` 改回 0.22、`kMobileGridQuarterStroke` 改回 0.7：

```
  Expected: a value greater than or equal to <0.4>
    Actual: <0.22>
     Which: is not a value greater than or equal to <0.4>
  test\b63_mobile_timeline_test.dart 496:7
00:08 +14 -1: Some tests failed.
```

探针跑完已把常量还原为 0.46 / 1（当前盘上值见 `:55-56`）。

### 4.4 good-green

```
00:07 +12: 一刻钟竖线可见（W1b 缺陷③） 一刻钟线达可见阈值：alpha ≥ 0.40、线宽 ≥ 1.0
00:07 +13: 一刻钟竖线可见（W1b 缺陷③） 层级不倒挂：整点仍强于一刻钟
00:07 +14: 一刻钟竖线可见（W1b 缺陷③） 每行恰好 3 条一刻钟竖线，落在 1/4、2/4、3/4
00:07 +15: All tests passed!
```

三个 test 分别锁：① alpha ≥ 0.40 且线宽 ≥ 1.0，并 `closeTo(kMobileGridQuarterAlpha, 1e-6)`；② 层级不倒挂（`hour.color.a > quarter.color.a`，且 `closeTo(kMobileGridHourAlpha, 1e-6)`）；③ `mobileQuarterLineXPositions(400) == [100, 200, 300]`、长度 3、`kGridCols == 4`（"每行恰好 3 条"）。

**判据口径如实说明**：本轮用的是「可测常量 + `mobileGridLinePaint` / `mobileQuarterLineXPositions` 辅助函数」（派工书允许），不是 paint-to-recorder。覆盖链条是「测试锁常量 → painter 经辅助函数消费常量」，`_MobileGridPainter` 不再保留任何硬编码的 alpha / 线宽。这不是端到端像素证据；真机观感仍要靠 §7 的真机验收。

**为什么颜色断言一律 `closeTo(..., 1e-6)`**：`Color.withValues` 按 float32 存分量，`0.46` 回读 `0.4599999785423279`、`0.55` 回读 `0.550000011920929`，等值断言会假红（首轮绿样就是这么红的）。

## 5. 门禁

### 5.1 `flutter analyze`（逐字）

`apps/desktop/build/w1b-analyze-02.log`，exit=0：

```
Analyzing desktop...
No issues found! (ran in 11.8s)
```

（首轮 `w1b-analyze.log` exit=1，唯一问题是我多加的 `import 'package:flutter/foundation.dart' show visibleForTesting;` —— material 已导出该符号，属 `unnecessary_import`。已删除该行。）

### 5.2 单文件测试

`apps/desktop/build/w1b-green-02.log`，exit=0，末行 `00:07 +15: All tests passed!`（15 = W1 既有 10 + W1b 新增 5，含缺陷③的三个 test）。

### 5.3 全量测试

全量以**分块累加**口径跑通。切法：`test/**/*_test.dart` 按路径排序后取模 4（55 / 54 / 54 / 54 = 217，与盘上实测 217 个一致），逐块 `flutter test <files...> --reporter compact`，日志 `apps/desktop/build/w1b-chunk-{1..4}.log`：

| 块 | 文件数 | 末行（原文） | 字节 | exit |
|---|---|---|---|---|
| 1 | 55 | `01:20 +439: All tests passed!` | 141 589 | 0 |
| 2 | 54 | `01:07 +425: All tests passed!` | 132 910 | 0 |
| 3 | 54 | `00:46 +333: All tests passed!` | 99 728 | 0 |
| 4 | 54 | `00:48 +341: All tests passed!` | 101 415 | 0 |
| 合计 | 217 | — | — | 全 0 |

累加 **+1538**，四块均 `All tests passed!`，日志内 `[E]` / `Some tests failed` / `TimeoutException` / `EXCEPTION CAUGHT` 零命中。盘上最近一次绿色单进程全量是 `build/b59w1_full_test.log`（12-05）的 `+1485`；本轮 +53，其中含 `b63_mobile_timeline_test.dart` 的 15 条（W1 既有 10 + W1b 新增 5）。

**口径如实说明**：分块累加 ≠ 单进程全量。本会话两次单进程全量都被**外部终止**，不是断言失败：

- `w1b-full.log`（04:39）到 `+1537` 被终止，末尾 `today_add_plan_item_time_test.dart: ③ … did not complete [E]`；该文件单独跑 `w1b-single-desktoptime.log` = `00:13 +3: All tests passed!`（exit=0）。
- `w1b-full-02.log`（03:24）到 `+1536` 被终止，末尾 `nav_shortcut_test.dart` 两条 `did not complete [E]`。

两份日志的非进度行里 `TimeoutException=0 / Crash=0 / exited=0`、无任何断言失败。`+1537` 与分块累加 `+1538` 只差 1 条，与「跑完倒数第一条时被杀」吻合。

**文件名回显不能当覆盖率判据**：compact reporter 会节流进度行。三文件探针 `w1b-multi-probe.log`（`b63_mobile_timeline_test` + `b14_inline_edit_test` + `app_paths_test`，`+46` 全绿，exit=0）只回显了 2 个文件名。故「217 个文件都跑了」的依据是：分块参数由盘上枚举生成（55/54/54/54 个真实路径），`flutter test` 对不存在的路径会直接报错，四块均 exit=0 且 `All tests passed!`；日志里出现的文件名数（102）只作下界。

## 6. 取舍与理由（汇总）

1. **整页统一滚动**，不做「内层视口 + 自动定位现在」。代价：进 tab 不再自动停在「现在」；收益：06:00–24:00 全程可达，且不再有两层同向滚动的手感冲突。
2. **移除 `viewportHeight`**，不留无操作参数。
3. **`_kAxisWidth` 40 → 44** 只是给刻度多 4px，真正的单行保障是 `FittedBox` + `maxLines: 1`。
4. **缺陷③只调既有线的可见度**，不新增线；整点必须仍强于一刻钟（`0.55 > 0.46`，且线宽相同）。
5. **测试宿主 `_host` 必须复刻唯一的外层页面滚动**（`SingleChildScrollView(padding: 16)`，`:33`）。否则 792 会被 600 的测试面压回并触发 RenderFlex 溢出，得到的是假失败。
6. **不新建测试文件**，判别用例全部追加进 `test/b63_mobile_timeline_test.dart`。

## 7. 未做 / 遗留（不属本会话范围）

- 真机验收（移动端时间轴实际手感、21 点后的可达性、一刻钟线在真机 DPI 下的观感）未做：本轮不构建 apk、不跑设备装置。
- **越界提醒**：时间轴从「≤560 内层视口」变成「整日 792 铺开」后，`reports/b61-android/b61_device_accept.py:303` 的 `T1_entry_button`（按滚动位置找入口按钮）预计会转红，应改 `_find_exact_scrolling`。该装置属控制器范围，本会话按 R1 未触碰。

## 8. 本轮工具坑（供后来者）

1. **`Move-Item` 的目标不能用变量**：`Permission denied for bash: Local hard safety policy blocked bash: recursive write/delete target cannot be verified`（`while (Test-Path $dst)` 拼出来的目标同样被拦）。必须写死字面量：
   ```powershell
   Move-Item 'F:\soft\00selfmade\practilog\apps\desktop\build\test_cache\build' 'F:\soft\00selfmade\practilog\apps\desktop\build\test_cache\build.bak-w1b2'
   ```
2. **PowerShell 单引号字符串里不能再放 `'`**：`'--- stdout: 'Expected' occurrences ---'` 直接语法崩（`意外的标记`），提取脚本改写为不内嵌单引号的形式。
3. **`Get-Content -Raw` 对空文件返回 `$null`**，随后 `.Trim()` 抛「不能对值为 Null 的表达式调用方法」。
4. **compact reporter 的输出里 `\r` 会把多行进度粘成一行**：解析前先 `-replace "\`r",""`。
5. **判定「全量真的跑全了」必须核对覆盖文件数**，不能只看 `+NNNN` 计数：被中途杀掉的进程同样会打出 `Some tests failed` 和一个看起来正常的计数（本次 102/217 文件、`+1537`）。核对办法：从日志里抓 `apps/desktop/test/(\w+_test\.dart)` 去重，与盘上 `test/*_test.dart` 数量比对。