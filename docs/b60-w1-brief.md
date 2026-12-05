# B60 W1 派工书 · 移动端记录页拆分与可用性修补

> 批次：B60 · 棒次：W1（唯一实现棒）
> 契约真源：**本派工书**（优先于 `docs\b60-plan.md` 正文；计划正文只作背景）
> 规范真源：`AGENTS.md` §2 铁律 R1–R9、§5 坑速查
> 执行方式：worker 子会话实现 + 自跑门禁；控制器只派工与盘上回读复核

## §1 目标（一句话）

把 `apps\desktop\lib\src\mobile\mobile_home.dart`（1,127 行）拆成按职责分文件，
并顺手补上两处真实缺陷（搜索框无障碍标签缺失、记录页全量构建条目），
外加用判据证明「软键盘弹出后详情弹层仍可达」（成立就只加回归锁，不动产品逻辑）。

**必须做到**：
1. `mobile_home.dart` 拆成 ≤ 500 行/文件，主文件 ≤ 400 行，**零行为变化**。
2. 记录页搜索框带可被无障碍树识别的标签（widget 断言 + 设备 dump 双证）。
3. 记录页改惰性渲染，N 条记录只构建可视行。
4. 键盘可达性有判据证明；已满足则只加回归锁。

## §2 写集（唯一允许改的路径，越界即判红）

**允许写**：

- `apps\desktop\lib\src\mobile\**`（新增 / 修改 / 新建文件）
- `apps\desktop\test\b60_mobile_records_test.dart`（新建）
- `reports\b60-w1\**`（你自己的门禁日志与报告落盘位置）

**禁止写（越界即 `VIOLATIONS>0`）**：

- `packages\**`（一个字都不许动 —— 三包测试数 363 / 177 / 94 必须一字不变）
- `apps\desktop\lib\main.dart`（`startDesktop` 分支逐字不动）
- `apps\desktop\pubspec.yaml`（不新增依赖）
- `apps\desktop\lib\src\mobile\mobile_data.dart` 与 `mobile_strings.dart`
  —— **只有一种例外**：如果你确实需要新增一条中文文案 getter（例如搜索框的无障碍标签文案），
  允许**追加**到 `mobile_strings.dart`，**不许改动任何既有 getter 的字面量**。
  新增文案请用 `[char]0x....` 之外的方式？—— 不，本条不适用：`.dart` 源允许中文，
  但必须 LF、无 BOM、`print(` 命中 0。
- 既有测试文件 `apps\desktop\test\b58_mobile_shell_test.dart`、
  `apps\desktop\test\b59_mobile_records_test.dart` —— **只读，不许改**。
- `docs\**`、`AGENTS.md`、`release\**`、`tools\**`、仓库根任何文件。

**零 git 写操作**：`commit` / `push` / `add` / `stash` / `checkout` / `tag` / `reset` 一律禁止。
只允许 `git -C F:\soft\00selfmade\practilog status --porcelain -uall` 这类只读命令。

**文件不出仓库**：所有产出必须落在 `F:\soft\00selfmade\practilog` 之内。
建目录 / 写文件前先核对路径前缀是 `F:\soft\00selfmade\practilog`（注意 `00selfmade` 里的 `d`，
历史上出过 `00selfmake` 的错别字事故）。

## §3 环境与命令（照抄，勿自创）

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$flutter='F:\soft\flutter\flutter\bin\flutter.bat'
```

- **跑全量 desktop 测试前必须先改名挪走缓存**（否则 OS Error 183 永久挂死）：

```powershell
$tc='F:\soft\00selfmade\practilog\apps\desktop\build\test_cache\build'
if(Test-Path $tc){ Rename-Item -Path $tc -NewName ('build.b60_' + (Get-Date -Format 'yyyyMMdd_HHmmss')) }
```

  只改名、不删除（R4 铁律：文件一律不删）。改完不要把归档目录删掉。

- 单个测试文件：`& $flutter test test\b60_mobile_records_test.dart --reporter compact`
  （工作目录必须是 `F:\soft\00selfmade\practilog\apps\desktop`；`flutter analyze` / `flutter test`
  都必须在 `apps\desktop` 目录下跑）。
- 静态分析：`& $flutter analyze` —— 必须**逐字**输出 `No issues found!`。
  （`flutter analyze` 会自动往 `apps\desktop\analysis_options.yaml` 追加 `- android/**`，
  这是已知副作用，属白名单内，不要手改回去。）

## §4 实现规格

### T1 拆分（纯搬家，零行为变化）

现状（`apps\desktop\lib\src\mobile\mobile_home.dart`，1,127 行）一个文件里混了五块：

| 现状类 | 归属 |
|---|---|
| `MobileShellHome` / `_MobileShellHomeState` / `MobileShellOffline` / `_OfflineTabRow` / `_MobileBottomBar` / `_TabSpec` / `kMobileStartupLogName` | 留在 `mobile_home.dart`（壳） |
| `_TodayTab` / `_StatChip` / `_HabitRow` / `_toggleHabitCheckin` | `mobile_today_tab.dart` |
| `_RecordsTab` / `_RecordsTabState` | `mobile_records_tab.dart` |
| `_EntryDetailSheet` / `_EntryDetailSheetState` | `mobile_entry_detail_sheet.dart` |
| `_CaptureTab` / `_CaptureTabState` | `mobile_capture_tab.dart` |
| `_EntryRow` | `mobile_home.dart`（两个 tab 共用的行组件） |

硬约束：

1. **文件名**固定为上面五个（`mobile_home.dart` / `mobile_today_tab.dart` /
   `mobile_records_tab.dart` / `mobile_entry_detail_sheet.dart` / `mobile_capture_tab.dart`），
   全部放在 `apps\desktop\lib\src\mobile\` 下。
2. **跨文件的类必须公开命名**（私有类 `_TodayTab` 不能留在别的文件里），公开成员必须带
   doc 注释（本仓 lint 要求）。
3. **`mobile_home.dart` 必须继续 `export` 拆分出去的四个文件**，这样
   `package:actlog/src/mobile/mobile_home.dart` 这条 import 路径继续能拿到全部公开符号 ——
   既有测试 `b58_mobile_shell_test.dart` / `b59_mobile_records_test.dart` 的 import 与断言
   **一个字都不许改**（它们只读）。
4. **key / 文案 / 交互 / 断言全部不变**。特别是下列既有 key 必须原样保留：
   `mobile-tab-*`、`mobile-habit-*`、`mobile-records-search`、`mobile-records-search-clear`、
   `mobile-records-filter-*`、`mobile-records-list`、`mobile-records-entry-<id>`、
   `mobile-entry-sheet`、`mobile-entry-title`、`mobile-entry-detail`、`mobile-entry-save`、
   `mobile-entry-mark-done`、`mobile-entry-mark-dropped`、`mobile-entry-delete`、
   `mobile-entry-delete-cancel`、`mobile-entry-delete-confirm`、
   `mobile-capture-title`、`mobile-capture-detail`、`mobile-capture-save`。
5. 行数判据：主文件 ≤ 400 行；`mobile\` 目录下每个文件 ≤ 500 行。
6. 拆分不得改变 `dart:io` / `core_data` / `core_db` / `core_domain` / `providers.dart` /
   `l10n` 的依赖关系 —— 移动端仍然**不 import** `window_manager` / `tray_manager` /
   `desktop_shell.dart`（B57 起的隔离纪律，拆文件后同样适用）。

### T2 搜索框无障碍标签

现状：记录页搜索框（拆出后在 `mobile_records_tab.dart`）的 `InputDecoration` 只有 `hintText`，
**没有任何语义标签** ⇒ 设备无障碍树里 `content-desc` 为空（B59 实测 `desc=""`）。

要求：

- 搜索框必须带**可被无障碍树识别**的标签。优先选**不改变视觉**的方案
  （例如在 `TextField` 外层加 `Semantics(label: ...)`，或 `InputDecoration` 的语义标签字段）。
- 文案走 `mobile_strings.dart` 的既有风格（新增一个 getter，例如
  `mobileRecordsSearchLabel`），**不许改任何既有 getter 的字面量**。
- **不许只凭源码推断「已经有标签了」**：必须给出
  ① widget 用例断言（`tester.getSemantics(...)` 拿到的 label 非空，且断言要真的会因为
  「删掉标签」而变红），② 设备侧 `uiautomator dump` 里该 `EditText` 的 `content-desc` 非空。
  若你试过 `Semantics(label:)` 但设备 dump 仍是空，就改用别的方案
  （例如 `InputDecoration.labelText`），并在报告里写明「这是视觉变化（多一个浮起标签），
  属观感项，需用户肉眼裁决」。

### T3 记录页惰性渲染

现状：记录页把标题 / 搜索框 / 筛选 chip / **全部**日期头 / **全部**条目拼成一个
`List<Widget> children`，交给 `ListView(children: children)` ⇒ N 条记录一次性构建 N 个行 widget。

要求：

- 改成**惰性**构建：把「日期头 + 条目」扁平化成一个模型列表，用 `ListView.builder`
  （或 `CustomScrollView` + `SliverList`）只构建可视行。
- **行为零变化**：日期倒序分组、日期头样式、条目 key（`mobile-records-entry-<id>`）、
  空态两态文案（「窗口内无记录」vs「没有匹配的记录」）、筛选 chip 行为、搜索即时过滤，
  全部与现在一致。既有 16 例 B59 断言必须原样通过。
- **判据要有鉴别力**：用例注入 N 条（例如 500 条）记录，断言「实际构建出来的条目行 widget 数
  远小于 N」。你必须在报告里给出**同一判据在改前实现下会判红**的对照说明
  （例如用改前的 `ListView(children: ...)` 写法临时跑一次同一断言并记录失败输出），
  否则这条判据没牙（R5：替代手段不算证据）。

### T4 键盘可达性（先证后改）

现状：`_EntryDetailSheet` 已经用 `Padding(bottom: MediaQuery.viewInsetsOf(context).bottom)`
+ `SingleChildScrollView` 顶起软键盘。B59 踩到的「保存按钮落空」是**取证时用了过期坐标**，
不是产品缺陷 —— 但目前没有任何用例锁住它。

要求：

- 加一条 widget 用例：给弹层注入 `MediaQuery.viewInsets.bottom = 300`（或更大），
  断言「保存 / 标记完成 / 标记已取消 / 删除」四个按钮**仍在可视区域内且可命中**
  （`tester.getRect` 与视口比较 + `tester.tap` 能触发回调 / `ensureVisible` 后可点）。
- **如果这条用例在现状下就通过** ⇒ **不许改产品逻辑**，只把用例留下锁住现状，
  并在报告里写明「现状已具备，本批只加回归锁」。
- **如果用例失败** ⇒ 才允许修，并必须在报告里写明：失败原文、修了什么、为什么这样修。
- 无论哪种情况，都不许把 `viewInsets` 顶起逻辑删掉。

### T5 测试

新建 `apps\desktop\test\b60_mobile_records_test.dart`，**≥ 10 例**，至少覆盖：

1. 拆分后既有 key 仍在（壳 / 今日 tab / 记录 tab / 录入 tab 至少各断言 1 个 key）。
2. 搜索框语义标签非空（且该断言对「删掉标签」有鉴别力）。
3. 惰性渲染：注入 500 条 → 构建出的条目行 widget 数 << 500（给出实测数字）。
4. 惰性渲染后**末尾条目仍可达**：滚到底能看到最后一条（不许因为惰性化把尾部数据丢了）。
5. 键盘顶起后保存按钮仍可达（T4 的用例）。
6. 既有行为未回归：搜索命中 / 不命中两态、筛选四态、搜索+筛选叠加各至少 1 例。

写法要求：

- 测试文件里**不许出现 `print(`**（本仓硬判据）；日志用 `debugPrint`。
- Dart 源：LF 行尾、无 BOM、`print(` 命中 0。
- 断言要写清楚「这条用例在什么情况下会变红」，不要写恒真断言。

## §5 自验门禁（worker 必须自跑，控制器会复跑）

1. `flutter analyze`（在 `apps\desktop` 目录）→ 逐字 `No issues found!`。
2. `flutter test --reporter compact`（desktop 全量）→ 全绿，用例数 = **1485 + 本轮新增例数**。
   你新增了几例，就在报告里写几例（控制器复跑时要用这个数字做 `-ExpectDesktopTests`）。
3. `packages\core_data` 363 / `packages\core_db` 177 / `packages\core_domain` 94：
   **测试数与改前完全一致**（你是零改动，若不一致说明你越界了）。
4. `git -C F:\soft\00selfmade\practilog status --porcelain -uall`
   → 只允许出现：`apps/desktop/lib/src/mobile/**`（M / ??）、`apps/desktop/test/b60_mobile_records_test.dart`（??）、
   `reports/b60-w1/**`（??）、以及 `apps/desktop/analysis_options.yaml`（M，flutter analyze 自动追加 `- android/**`）。
   **其它任何路径出现 = 越界**，必须改回去。
5. 行数回读：`mobile_home.dart` ≤ 400 行；`mobile\` 下每个文件 ≤ 500 行。

## §6 交付物

1. 产品代码：`apps\desktop\lib\src\mobile\` 下的拆分结果 + 三处改动。
2. 测试：`apps\desktop\test\b60_mobile_records_test.dart`。
3. 报告：`reports\b60-w1\w1-report.md`，必须含：
   - 交付文件清单（路径 / 字节 / 行数）
   - 每条判据的**实测原文**（analyze 原文、desktop 全量最后一行的用例数、三个包的用例数、
     `git status --porcelain -uall` 全文）
   - T2 的语义标签**双证**（widget 断言 + 设备 dump 的 `content-desc` 片段，若设备不可用则
     如实写「设备腿未做，遗留」并给出 widget 腿的原文）
   - T3 的**鉴别力对照**（改前写法在同判据下的失败输出）
   - T4 的结论（现状已具备 / 已修，含原文）
   - 诚实边界：哪些没做、哪些没验、哪些只是推断
4. 日志：`reports\b60-w1\` 下放 analyze / desktop 全量 / 三包的原始日志。

## §7 禁止事项（重申）

- 不许改 `packages\**`、不许改 DB schema、不许新增依赖、不许改 `main.dart` 的桌面分支。
- 不许改既有测试文件（`b58_*` / `b59_*`）。
- 不许做任何 git 写操作。
- 不许把文件写到仓库外。
- 不许为了让门禁变绿而删测试、改判据、放宽阈值。
- 不许把「没做」写成「已做」；拿不到证据就如实登记为未做 + 遗留（R5）。
