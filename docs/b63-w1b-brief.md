# B63 W1b 派工书 · 移动时间轴三缺陷修复（控制器 → worker）

> 本文件是 W1b 批的唯一实现依据。冲突优先级：用户当轮决定 > 本派工书 > b63-plan 正文 > handoff > README。
> 证据优先级：实测 > 运行时产物 > 源码 > 文档转述。
> 本批性质：**W1 已交付但用户真机验收发现三条真实缺陷，出口判据⑥被当轮撤回 ⇒ P1 未完成、W2 暂缓**。W1b 只修这三条，修后由控制器重走门禁 → arm64 构建 → 设备核对 → 交用户重新装机确认⑥；⑥真正通过后才推进 W2。

---

## 0. 用户当轮原话（最高优先，逐字）

> 纠正：时间轴无法完整显示，拉动到21:00，下面就无法显示了。另外，时间有换行，需要避免。另外，增加竖线，把小时分割成四个区块

拆成三条缺陷：
- **缺陷①**：时间轴无法完整显示，拖到 21:00 以下就滚不动 / 显示不出（须能完整看到全天 06:00–24:00）。
- **缺陷②**：小时刻度文字有换行，须避免（任何字号下都不换行，尤其 200% 大字号）。
- **缺陷③**：增加竖线，把每个小时分割成四个区块（一刻钟格）。

---

## 1. 必读序（动手前按序读全，给全路径）

1. `F:\soft\00selfmade\practilog\AGENTS.md` —— 完整读，重点 §2 铁律 R1–R9、§3 验证装置地图、§5 本机工具坑、§6 权威导航、§7 状态快照。
2. `F:\soft\00selfmade\practilog\docs\b63-plan.md` —— §4 P1 六条出口判据（尤其⑥）、§7 执行日志。
3. `F:\soft\00selfmade\practilog\docs\b63-w1-brief.md` —— W1 派工契约先例（写集纪律、移动壳三纪律、key 全集）。
4. `F:\soft\00selfmade\practilog\docs\b63-w1-report.md` —— W1 交付物与写集合规证据。
5. `F:\soft\00selfmade\practilog\docs\handoff-b62-20261206.md` —— B62 收口背景（推送链路、git 写人工验收点）。
6. 源码（本批改动靶子，控制器已盘上实读坐实，worker 须自行复核）：
   - `apps\desktop\lib\src\mobile\mobile_timeline.dart`（871 行）
   - `apps\desktop\lib\src\mobile\mobile_today_tab.dart`（247 行）
   - `apps\desktop\lib\src\mobile\mobile_timeline_rules.dart`（98 行，**只读不改**，见 §3）
   - `apps\desktop\lib\src\widgets\timeline\slot_state.dart`（470 行，**只读不改**）
   - `apps\desktop\lib\src\widgets\timeline\slot_layout.dart`（**只读不改**）
   - `apps\desktop\test\b63_mobile_timeline_test.dart`（W1 既有 10 例）

---

## 2. 基线（盘上回读坐实，勿信摘要转述）

- HEAD = `d1c3e09e9df615c0228a0ff46d3508deb79b8064`（= origin/main）。
- 工作树 9 项（W1 改动 + 控制器存档，全部待 B63 批提交须用户新授权，**worker 不做任何 git 写操作**）：
  - `M apps/desktop/lib/src/mobile/mobile_strings.dart`
  - `M apps/desktop/lib/src/mobile/mobile_today_tab.dart`
  - `M apps/desktop/test/b59_mobile_records_test.dart`
  - `?? apps/desktop/lib/src/mobile/mobile_timeline.dart`
  - `?? apps/desktop/lib/src/mobile/mobile_timeline_rules.dart`
  - `?? apps/desktop/test/b63_mobile_timeline_test.dart`
  - `?? docs/b63-w1-brief.md`
  - `?? docs/b63-w1-device-verify.md`
  - `?? docs/b63-w1-report.md`
- 桌面测试当前基线 **1533**（core_data 363 / core_db 177 / core_domain 94）。W1b 若新增测试须把新总数报给控制器，控制器据此设 `-ExpectDesktopTests`。

---

## 3. 写集（R1 硬约束 · 越界即 FAIL）

**允许改 / 新增（恰这些）：**
- `apps/desktop/lib/src/mobile/mobile_timeline.dart` —— 缺陷①②③主靶子（滚动结构、`_MobileAxis`、`_MobileGridPainter`）。
- `apps/desktop/lib/src/mobile/mobile_today_tab.dart` —— 仅当缺陷①的嵌套重构确需动外层时；优先把改动收在 mobile_timeline.dart。
- `apps/desktop/test/b63_mobile_timeline_test.dart` —— 追加判别性测试（好坏样本各跑一次）。
- `docs/b63-w1b-report.md` —— 交付报告（新建）。

**禁止改（明确排除，理由随附）：**
- `mobile_timeline_rules.dart`：窗口 `kMobileDayWindow = DayWindow(6, 24)` 已坐实正确（06:00–24:00），**缺陷①不是窗口太短，严禁扩窗口或改 endHour**。
- `slot_state.dart` / `slot_layout.dart`：桌面共享几何真源，改它会波及桌面 today_page / DayGrid 并可能把一批既有测试变假绿。修复必须收在移动层。若 worker 认为非改共享件不可，**停下来在报告里标红交控制器裁决，不得擅改**。
- `mobile_home.dart` / 底栏 / `kMobileTabIds` / b58 探针期望：属 W2 范围，本批不动。
- 任何冻结验证装置（`reports\b57-android-gate.ps1`、`b60_device_accept.py`、`b61_device_accept.py`）：不改。
- 任何 git 写操作（add / commit / push / tag / rebase）：一律人工验收点，worker 不做。
- 不构建 apk、不跑设备装置（控制器负责）。

---

## 4. 三缺陷：坐实根因 + 修复方向 + 判别性测试

### 缺陷① · 时间轴无法完整显示（拖到 21:00 以下滚不动）

**坐实根因（控制器盘上实读）：**
- 窗口正确：`mobile_timeline_rules.dart:24-25` `kMobileDayWindow = DayWindow(startHour: kGridStartHour=6, endHour: kGridEndHour=24)` ⇒ 06:00–24:00、18 行；`slot_state.dart:25/28/31/43` 坐实 kGridRows=18、kGridHeight=792。**窗口未截断晚间，排除「窗口太短」假设。**
- 嵌套同向竖向滚动冲突：
  - 外层 `mobile_today_tab.dart:50` `RefreshIndicator` → `:64` `SingleChildScrollView(physics: AlwaysScrollableScrollPhysics)` → Column → `:90` `MobileTimelineSection`。
  - 内层 `mobile_timeline.dart:138` `SizedBox(height: budget)` → `:144` `SingleChildScrollView(controller: _scroll, physics: ClampingScrollPhysics)` → `:147` `SizedBox(height: layout.totalHeight=792)`。
  - `budget = min(totalHeight, (screenHeight×0.55).clamp(260,560)) ≤ 560`（:129-136）⇒ 内层是一个**裁剪视口**，maxScrollExtent = 792 − budget ≥ 232。
  - `_jumpToNow`（:109-123）把内层 offset 停在「现在」居中处。当 now≈16:00 时内层视口约显示 11:00–21:00。
- 症状机理：内层裁剪视口嵌在外层页面滚动里，两个同向 Scrollable 争手势 arena。自然拖拽要么被外层抢去滚整页（内层 offset 不动，永远停在 ~21:00），要么内层滚到 maxScrollExtent 即钳住、剩余拖拽不交还外层。无论哪种，**21:00–24:00 这段被压在内层视口下沿 / 屏幕折叠线下方，用户够不到**。这与用户「拉动到21:00下面就无法显示」逐字吻合。

**修复方向（推荐 a，worker 可选最小正确解，但须先复现）：**
- **(a) 消除竞争的内层滚动**：去掉内层 `SingleChildScrollView` 与 `SizedBox(height: budget)` 裁剪，让时间轴按自然全高 `layout.totalHeight`（空态 792）直接铺在今日页外层滚动里。整页（含完整 06:00–24:00 时间轴）由外层 `SingleChildScrollView` 统一滚动，拖拽任何位置都能把任意小时带进视口。`_jumpToNow` 随之改造：或改为对「现在」线做 `Scrollable.ensureVisible`（滚外层页面），或去掉自动跳转（now 线仍绘制，用户滚到即见）。`_scroll` controller 若不再需要则一并清理，避免 dispose 悬挂。
- (b) 备选：保留紧凑视口但用协调滚动（NestedScrollView / 自定义 ScrollCoordinator）让内外层正确交接手势。复杂度与回归风险高，**非首选**；若选 b 须在报告说明为何 a 不可行。
- 无论 a/b，**硬要求**：全天 06:00–24:00 每一行（尤其 23:00、24:00 末行）都能被自然滚动带进可见视口；now 线仍按 `_yOfMinute` 正确绘制；不写死高度（遵守移动壳三纪律）。

**判别性测试（须能看见坏样本）：**
- 先复现：在旧嵌套结构下写一个 widget 测试，pump 今日页（或 `MobileTimelineSection` 置于可滚动页面），把**外层页面**滚到底，断言末行（`find.text('23:00')` 或末格 key `mobile-timeline-slot-1425`＝23:45）**可见 / hitTestable / 落在屏幕视口内**。旧结构下内层裁剪视口把末行挡在内层 off-viewport 区 ⇒ 该断言**失败**（坏样本）。
- 再验证：施加修复后同一断言**通过**（好样本）。
- 报告里贴两次运行的真实输出（坏样本红 / 好样本绿），证明判据有鉴别力（0 命中≠生效，须看见坏样本）。
- 注意 pitfall ㉗：非惰性构建下 `find.text` 可能仍 findsOneWidget，**鉴别点必须是「可见性」（hitTestable / 视口内坐标），不是「存在性」**。折叠线以下行断言前须 `ensureVisible` + `pump`（pitfall ㉚）。

### 缺陷② · 小时刻度文字换行

**坐实根因：** `mobile_timeline.dart:271-305` `_MobileAxis`：每行 `SizedBox(height: rowHeights[row])` → `Align(topRight)` → `Padding(right:6, top:2)` → `Text(formatMinute(...), style: labelSmall + tabularFigures)`。**Text 无 maxLines / softWrap / FittedBox**。轴宽 `_kAxisWidth=40` − 右 padding 6 = 34px 可用，大字号（200%）下「HH:mm」5 字符放不下 ⇒ 换行成两行。

**修复方向：** 给刻度 Text 加 `maxLines: 1` + `softWrap: false`，并用 `FittedBox(fit: BoxFit.scaleDown)` 包裹（必要时适度增 `_kAxisWidth`），保证任何字号下单行不换行、不 overflow。遵守移动壳三纪律之「200% 字号不 overflow」。

**判别性测试：** pump 时间轴 / `_MobileAxis`，设 `MediaQuery` textScaler = 2.0（200%），断言刻度单行渲染（render box 高度 ≤ 单行高，或 `tester.takeException()` 为 null 无 overflow）。旧代码 200% 在 34px 宽换行 / overflow ⇒ 失败（坏样本）；新代码单行 ⇒ 通过（好样本）。贴两次真实输出。

### 缺陷③ · 竖线把每小时分成四个一刻钟区块

**坐实根因：** `mobile_timeline.dart:308-343` `_MobileGridPainter` **已画**竖直一刻钟线：`for col 1..kGridCols-1`（即 col 1,2,3）`x = col×size.width/kGridCols`，`drawLine(x,top → x,bottom, quarter)`。但 quarter Paint `alpha 0.22 / strokeWidth 0.7`（:324-326）极淡，用户看不见。hour Paint `alpha 0.55 / strokeWidth 1`（:321-323）。网格 = 18 小时行（纵）× 4 一刻钟列（横），竖线分每行 4 列，横线分 18 行。

**修复方向：** **增强既有竖线可见度，不是新增第二套线**（避免重复线）。把 quarter Paint 的 alpha 提到可辨档（建议 ≥ 0.45，与 hour 线 0.55 拉开层次但清晰可见）、strokeWidth 提到 ≥ 0.9–1.0。保持 hour 横线仍强于 quarter 竖线（层次分明）。最终观感由用户真机裁决（控制器模型不能读图，像素观感交用户）。

**判别性测试：** 竖线可见度难以纯像素断言（模型不能读图）。worker 取一个可测口径：把 quarter / hour 的 alpha、strokeWidth 收为可测常量或以 paint-to-recorder 检查，断言 quarter alpha ≥ 阈值、strokeWidth ≥ 阈值，且每行恰画 3 条竖线（col 1,2,3）。旧值（0.22 / 0.7）须低于阈值 ⇒ 坏样本红；新值 ⇒ 好样本绿。贴两次真实输出。若采用 golden，须说明基线来源；不强制 golden。

---

## 5. 约束与禁令（R2 / R5 / 移动壳三纪律）

- **移动壳三纪律**：① 不 import 桌面平台件（window_manager / tray_manager / desktop_shell）；② 数据全真（core_data 仓储，不造假数据）；③ 不写死高度（200% 字号不 overflow）。
- **worker 自跑** analyze + test 并报数：
  - 镜像必须进程内设置：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'`、`$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。
  - `& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze` ⇒ 期望逐字 `No issues found!`。
  - `& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact` ⇒ 报新总数（基线 1533，新增测试后须 > 1533）。
  - 跑全量前先把 `apps\desktop\build\test_cache\build` **改名挪走**（`Move-Item`，不删），否则 OS Error 183 挂死。
  - compact 报告器 `\r` 覆盖 ⇒ 用例数 `Get-Content -Raw` 正则 `\+(\d+)` 取最大、判绿看 `All tests passed`。
- **官方门禁由控制器跑**（task51-gate.ps1，含写集登记）；worker 不跑官方门禁、不构建 apk、不跑设备装置。
- **R4 不删文件**：改名归档用 `Move-Item` 全字面路径。
- **R5 证据纪律**：结论打运行时产物；判据须能看见坏样本；先枚举现场再分析；重跑前归档上一轮证据。
- **reports\ 新增 .ps1 须纯 ASCII + CRLF + 无 BOM**（worker 一般只写 dart + docs；docs 用 LF）。
- **不做任何 git 写操作**（B63 批提交须用户当轮新授权，D1 已用毕）。
- 冻结装置不改；桌面共享几何件不改（见 §3）。

---

## 6. 交付物

`docs\b63-w1b-report.md`（新建，LF），须含：
1. **写集合规**：`git -C $root status --porcelain=v1 -uall` 真实输出 + `git diff --stat`，证明改动恰落在 §3 允许写集内（越界即 FAIL）。
2. **三缺陷修复说明**：每条改了什么、为何这样改（对应 §4 根因）。
3. **判别性测试证据**：每条缺陷的坏样本（旧代码红）/ 好样本（新代码绿）两次真实运行输出。
4. **analyze 逐字结果**（`No issues found!`）+ **test 新总数**（给控制器设 `-ExpectDesktopTests`）。
5. **诚实边界**：未做真机界面验收（控制器负责设备核对 + 用户装机确认⑥）；缺陷③最终观感交用户裁决。
6. 若动了 `mobile_today_tab.dart` 或认为需改共享件，明确说明理由（共享件须停手标红交控制器）。

---

## 7. 验收判据（控制器侧，worker 交付后由控制器核）

- 三缺陷各有判别性测试且坏样本红 / 好样本绿。
- analyze 逐字 `No issues found!`；test 全绿、新总数 ≥ 1533。
- 写集恰在 §3 允许范围内（porcelain 实证）。
- 控制器随后：官方门禁 PASS → arm64 分包构建（旧包先改名归档）→ 设备核对（b57 release + b61 debug，先 grant POST_NOTIFICATIONS、settle 充分）→ 交用户重新装机确认⑥。
- **⑥真正通过后才打勾 P1、派 W2**；本批不推进 W2。

---

## 8. 范围外（明确不做）

- W2（待办池 G2 + 循环 G3）、底栏加 tab、kMobileTabIds / b58 探针期望同步。
- 桌面 today_page / DayGrid 行为变更。
- 扩窗口 / 改 kMobileDayWindow endHour（窗口已正确）。
- 新增第二套一刻钟竖线（既有竖线增强即可）。
- 任何 git 写、apk 构建、设备装置运行、冻结装置改动。
