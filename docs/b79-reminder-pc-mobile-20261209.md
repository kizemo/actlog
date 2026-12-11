# B79 · 计划条目双端提醒（PC 右下角 + Android 通知）

- 批次：B79
- 开工日期：2026-12-09
- 上游：`docs/b78-release-1.2.20-20261209.md`（发布台账，1.2.20+18 已上站 aiec.fun）
- 本轮性质：**新功能**（不是发布轮）
- 源版本基线：`1.2.20+18`；本轮完成后版本号如何抬升见 §9（未拍板前不抬）

---

## §1 需求（用户当轮原话口径）

1. 在日志主界面中，把任务添加到计划时（包含待办、习惯、学习等**全部**入口），
   增加两个**可独立勾选**的选项：**PC 端提醒**、**手机端提醒**。
2. 若设置了提醒：
   - **PC 端**：在任务开始时间点，屏幕**右下角**浮出提醒，使用 **Windows 自带机制**；
   - **手机端**：使用 **Android 自带机制**发出提醒。
3. 不得引入第三方通知插件（沿用 `apps/desktop/lib/src/notification_init.dart`
   既有纪律：现有实现是纯原生 MethodChannel，没有 `flutter_local_notifications`）。

---

## §2 盘上现状（本文件写作时实测，非摘要转抄）

### §2.1 数据层已经存在提醒模型 —— 但桌面端零使用

| 事实 | 证据 |
|---|---|
| `reminder` 表自 schema v1 就存在 | `packages/core_db/lib/src/tables.dart:846` `class Reminder extends Table`，`tableName => 'reminder'` |
| 多态目标 | `target_type IN ('plan_item','todo','habit','project')`，见 `tables.dart:897-898` |
| 已有字段 | `id / targetType / targetId / remindAt / repeatRule('none') / repeatDetail('') / enabled(1) / lastFiredAt(可空) / createdAt / updatedAt / deletedAt / originDeviceId / rev` |
| 无「通道」概念 | 表里**没有** pc/mobile 之分 —— 两个勾选必须落成新列 |
| domain 实体存在 | `packages/core_domain/lib/src/entities.dart:833` `final class Reminder extends SyncEntity` |
| 枚举存在 | `packages/core_domain/lib/src/enums.dart:426` `enum ReminderTargetType` |
| **桌面端零使用** | 全仓 `[Rr]eminder` 命中：`core_data` **0**、`apps/desktop/lib` **0**；仅 core_db/core_domain + 测试命中 |
| 无 ReminderRepository | `core_data` 无任何 reminder 文件 |
| 无任何调度/触发代码 | 无 AlarmManager 调用、无 Windows 通知桥（除 `init` 一条） |

**结论**：本轮不需要新造表，需要 ①给 `reminder` 加两列通道位 ②补 core_data 仓储
③补桌面端 UI ④补 PC 原生气泡 ⑤补 Android AlarmManager 桥。

### §2.2 计划条目写入只有一条路径

`grep createPlanItem|upsertPlanItem|savePlanItem|insertPlanItem` 在 `apps/desktop/lib`
只有 **1 个文件 7 处命中**：`apps/desktop/lib/src/widgets/timeline/timeline_store.dart`。

⇒ 提醒的写入点应当收敛到「时间轴 store 创建计划条目」这一处之后的接线，
而不是在 4 个 UI 入口各写一遍落库逻辑。

### §2.3 现有 Android 通知能力

`apps/desktop/lib/src/notification_init.dart`：
- 通道 `MethodChannel('com.fluxlog.app/notify')`，当前**只有 `init` 一个方法**；
- 建渠道 → 申请 `POST_NOTIFICATIONS` → 发一条欢迎通知，返回 `granted|denied`；
- 契约行格式 `b58.notify.init=OK permission=...`；
- 非 Android 平台整体 no-op。

`apps/desktop/android/app/src/main/kotlin/com/fluxlog/app/MainActivity.kt`：
有 `ensureNotificationChannel()`、`postWelcomeNotification()`，**无 AlarmManager、无 Receiver、无定时调度**。

### §2.4 Windows 侧现状

`apps/desktop/windows/runner/` 只有：`main.cpp / flutter_window.cpp(.h) / win32_window.cpp(.h) /
utils.cpp(.h) / Runner.rc / runner.exe.manifest / resources/app_icon*.ico`。

⇒ 没有现成的 C++ MethodChannel 注册点，需要在 `flutter_window.cpp` 里新增。

### §2.5 schema 版本

`packages/core_db/lib/src/migrations.dart:55` `const int currentSchemaVersion = 10;`
注释明确纪律：**改动结构 = 版本号 +1 + 迁移分支，不允许原地改既有表的定义**。

`plan_item.origin_ref` 的注释（`tables.dart:347-349`）规定：升级走 `ALTER TABLE ADD COLUMN`，
新列**必须声明在最后一列**，否则新建库与升级库物理列序不一致，会被
`test/schema_consistency_test.dart` 的末列断言拦下。该纪律对 `reminder` 同样适用。

---

## §3 架构裁决（控制器定，worker 不得自行改口径）

### §3.1 数据模型：复用 `reminder` 表，追加两列

```
reminder.notify_pc      INTEGER NOT NULL DEFAULT 0   -- 0/1
reminder.notify_mobile  INTEGER NOT NULL DEFAULT 0   -- 0/1
```

- 两列都追加在 `rev` 之后，顺序固定 `notify_pc` → `notify_mobile`。
- `CHECK` 约束按既有风格：`notify_pc IN (0,1)`、`notify_mobile IN (0,1)`。
- **不加新表、不改既有列、不改既有枚举**。
- schema 版本 `10 → 11`，迁移分支只做两条 `ALTER TABLE ADD COLUMN` + 两条 CHECK
  （SQLite 不能 ALTER 加 CHECK，故约束只体现在 `tables.dart` / 新建库路径；
  升级库不加 CHECK —— 这与 `plan_item.origin_ref` 的先例一致，需在迁移测试里
  断言列存在与默认值，**不断言 CHECK**）。

> 为什么不用「同一个 planItem 写两行 reminder」：没有通道字段就无法区分哪一行是 PC、
> 哪一行是手机，且会破坏「一个目标一条提醒配置」的直觉。两列更小、可测、可回填。

### §3.2 domain 层

`Reminder` 实体新增：
```dart
final bool notifyPc;      // 默认 false
final bool notifyMobile;  // 默认 false
```
同步更新 `validated()`、`copyWith()`、以及实体 ↔ 行的映射（含 `toRow`/`fromRow`）。

### §3.3 core_data 新仓储（W2 依赖此签名，W1 必须按此实现）

```dart
class ReminderRepository {
  /// 某目标现有的提醒（未墓碑）。
  Future<List<Reminder>> listForTarget(ReminderTargetType type, String targetId);

  /// 计划条目的提醒 upsert：两个勾选都为 false ⇒ 墓碑掉已有行并返回 null。
  Future<Reminder?> upsertForPlanItem({
    required String planItemId,
    required int remindAt,      // Unix ms，= planItem.plannedStart
    required bool notifyPc,
    required bool notifyMobile,
  });

  /// 到期待触发（enabled=1、deleted_at IS NULL、remind_at <= at、至少一个通道为 1）。
  Future<List<Reminder>> dueAt(int atMs);

  /// 标记已触发：last_fired_at = firedAt、updated_at = firedAt、rev + 1。
  Future<void> markFired(String reminderId, int firedAt);
}
```

纪律：
- 所有写操作必须写 oplog（照抄 `core_data` 既有仓储范式，如 plan item / todo 仓储）。
- 删除 = 墓碑（`deletedAt` 非空 + rev+1），不做物理删除（R4 同源纪律）。
- 时间一律 Unix 毫秒。

### §3.4 桌面端 UI

- 新增可复用组件 `ReminderCheckboxes`（两个 `CheckboxListTile` / 复选，Key：
  `reminder-pc-checkbox`、`reminder-mobile-checkbox`），默认**都不勾**。
- 接入**全部**「添加到计划」入口（W2 自行枚举并逐条列出，至少包含）：
  1. 时间轴空档新建（`slot_range_dialog.dart` / `slot_fill.dart`）
  2. 待办池 → 计划（`pages/todo_pool_page.dart`）
  3. 习惯回填
  4. 学习加入计划（`widgets/learning/add_learning_plan_dialog.dart`，Key `learning-plan-dialog`）
- 确认时：若任一通道勾选且该计划条目有 `plannedStart`，调用
  `upsertForPlanItem(remindAt: plannedStart, ...)`；若无 `plannedStart`（未排时刻），
  UI 需禁用两个勾选框并给出说明文案（不能悄悄丢弃用户勾选）。
- 计划条目被取消/删除时，同步墓碑其 reminder（W2 在 `timeline_store` 的删除路径接一次）。

### §3.5 PC 端触发（Windows 自带机制）

- Dart 侧新增 `ReminderScheduler`（`apps/desktop/lib/src/reminders/`）：
  - 应用启动后 + 每分钟（或按最近到期精确延时，二者取更早）查 `dueAt(now)`；
  - 命中 → 经 MethodChannel `com.fluxlog.app/pc_notify` 调原生 → 成功后 `markFired`；
  - 已在本次进程内触发过的 id 不重复弹（幂等）；
  - 纯 Dart 可单测（注入 clock 与 channel）。
- C++ 侧在 `flutter_window.cpp` 注册同一通道，方法 `bubble`，参数 `title` / `body`：
  - 隐藏消息窗口（`HWND_MESSAGE`）+ `Shell_NotifyIcon(NIM_ADD)` + `NIF_INFO`
    （`NIIF_INFO`，`szInfoTitle` / `szInfo`）→ 右下角气泡；
  - 气泡显示后 `NIM_DELETE` 清理图标（或超时清理），不常驻托盘；
  - 返回 `"OK"` / 失败原因字符串，便于 Dart 侧断言。
- **不引 WinRT Toast、不注册 AUMID、不要求开始菜单快捷方式**（免安装包语义变化）。

### §3.6 手机端触发（Android 自带机制）

- `MainActivity.kt` 通道 `com.fluxlog.app/notify` 追加方法：
  - `schedule`（参数 `id`/`atMs`/`title`/`body`）→ `AlarmManager.setExactAndAllowWhileIdle`；
  - `cancel`（参数 `id`）；
  - 保留既有 `init` 行为不变（契约行 `b58.notify.init=...` 不得改）。
- 新增 `ReminderReceiver`（BroadcastReceiver）：收 `PendingIntent` → 发通知
  （渠道沿用 `com.fluxlog.app/notify`，`IMPORTANCE_DEFAULT`）。
- `AndroidManifest.xml` 补：`POST_NOTIFICATIONS`（已有则不动）、
  `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM`、`RECEIVE_BOOT_COMPLETED`、receiver 声明。
- 精确闹钟不可用时（`canScheduleExactAlarms()==false`）降级为 `setAndAllowWhileIdle`，
  并在返回串里如实标注 `exact=false`，**不得假装精确**。
- 重排策略：**Dart 侧负责**。启动时与每次 reminder 增删改后，把「未来 7 天内、
  enabled、未墓碑、notifyMobile=1」的行全量 `cancel` + `schedule`（幂等）。
  原生侧不做 DB 读取、不做开机自启重排（`BOOT_COMPLETED` 只做无操作占位或不做，
  以 Dart 启动重排为准）——这样只有一处真相。

---

## §4 写集划分（R1/R8）

| 阶段 | 执行者 | 写集 |
|---|---|---|
| W1 数据层 | worker 子会话 | `packages/core_domain/**`、`packages/core_db/**`、`packages/core_data/**` |
| W2 桌面端 | worker 子会话 | `apps/desktop/lib/**`、`apps/desktop/windows/**`、`apps/desktop/android/**`、`apps/desktop/test/**` |
| 台账/计划 | 控制器 | `docs/**`、`reports/**`、`AGENTS.md`、`progress.md`、`handoff*.md` |

- W1 与 W2 **串行**（W2 依赖 W1 的仓储 API）。
- 控制器不写 `apps/**` / `packages/**`（R1）。
- 收口跑越界比对，判据 `VIOLATIONS=0`（sha diff + mtime 窗口双判据）。

---

## §5 门禁判据

跑批前置（R2）：
1. 进程内设镜像：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`
2. 把 `apps/desktop/build/test_cache/build` 用 `Move-Item` 改名挪走（不删）。

基线（B79 收口实测，取自 `reports\b79-gate-run3.txt` 全文，RUN_AT=2026-12-09 23:45:32）：

| 目标 | 命令 | B79 实测 | 期望值 |
|---|---|---|---|
| desktop analyze | `flutter analyze` | 逐字 `No issues found!` | VERBATIM |
| desktop test | `flutter test` | 1661 | 1661（`DESKTOP_BASELINE=1401`、`DELTA=260`） |
| core_data | `dart test` | 372 | 372 |
| core_db | `dart test` | 212 | 212 |
| core_domain | `dart test` | 94 | 94 |
| core_sync | `dart test` | 38 | 38 |

一键门禁：`reports\task51-gate.ps1 -ExpectDesktopTests <当轮新数>`（精确等值比较）。
门禁脚本内的包测试期望值已同步登记：`'core_data.test' = 372`、`'core_db.test' = 212`。

---

## §6 W1 验收（派工时逐条写进 prompt）

- [x] `core_domain` `dart analyze` 逐字 `No issues found!`；`dart test` 全绿，条数 ≥ 94。
      （实测 94；`ANALYZE=VERBATIM`、`EXIT=0`）
- [x] `core_db` 同上，条数 ≥ 209；迁移测试新增 v10→v11 用例（断言两列存在、默认 0、
      升级库与新建库逐列等价由 `schema_consistency_test.dart` 覆盖）。
      （实测 212；新用例 `packages/core_db/test/b79_reminder_notify_migration_test.dart`，3 例；
      v11 白名单与 `parseNamedConstraints` 已同批改）
- [x] `core_data` 同上，条数 ≥ 363；新增 `ReminderRepository` 单测：
      upsert 新行 / 更新既有行 / 双勾全 false 落墓碑 / `dueAt` 边界（`remind_at == at`
      命中、`at-1` 不命中、墓碑不命中、`enabled=0` 不命中、两通道皆 0 不命中）/
      `markFired` 写 `last_fired_at` 与 rev+1 / oplog 有对应行。
      （实测 372；`packages/core_data/test/reminder_repository_test.dart` 9 例，含 W5 补的
      「未触发过才命中，`markFired` 之后退出 due 集合」）
- [x] `connection.g.dart` 由 `build_runner` 重新生成（不得手改）。
- [x] 不修改 `apps/**`；不删任何文件；Dart 源 LF、无 BOM、`print(` 计数 0。
- [x] 报告自带证据：命令原文 + 关键读数 + 行号，不写「应该/大概」。

---

## §7 W2 验收（W1 完成后派）

- [x] 全部「添加到计划」入口都有两个勾选框，且入口清单在交付说明里逐条列出（文件:行号）。
      （4 个实例化点：`pages/today_page.dart:733`、`pages/todo_pool_page.dart:174`、
      `widgets/learning/add_learning_plan_dialog.dart:155`、`widgets/timeline/slot_range_dialog.dart:180`）
- [x] 无 `plannedStart` 时勾选框禁用 + 文案，不静默丢弃。
- [x] PC：`flutter test` 覆盖 `ReminderScheduler`（注入 clock + fake channel）：
      到点触发一次、重复不触发、`markFired` 被调用。
      （`apps/desktop/test/reminders/reminder_scheduler_test.dart` 7 例）
- [ ] PC 原生肉眼气泡画面：**未达成**。环境阻断（`OpenInputDesktop`=0，见 §11.4）。
      替代证据：DB 侧 `reminder.last_fired_at` 由 NULL 变非空 ⇒ 原生 `Shell_NotifyIconW`
      已成功返回（§11.3）；该证据不能替代画面。
- [ ] Android 真机 `adb shell dumpsys alarm` 与到点通知截图：**未达成**。
      未获授权覆盖机上已装 1.2.20 正式包（§11.4 / §11.6）。静态证据：`aapt2` 见三权限与
      `receiver` 的 `exported=false`，`classes10.dex` 含 `Lcom/fluxlog/app/ReminderReceiver;`。
- [x] desktop `flutter analyze` 逐字 `No issues found!`；`flutter test` 全绿且条数 = 当轮新数。
      （1661 = 1661、`ATTEMPTS=1`、`RETRY=NONE`）
- [x] Windows 与 Android 双端构建通过（Android 固定 `--target-platform android-arm64`）。
      （Windows `flutter build windows --debug` EXIT=0；APK EXIT=0 / 118,593,367 B /
      sha16 `87919C34765FB72C`）

---

## §8 已知边界 / 不做的事（本批）

1. **不改**计划条目 `plannedStart` 后自动跟随更新 reminder 时刻 —— 编辑联动列为下一批
   （会影响时间轴拖动路径，风险面大）。本批只保证「添加时设置」。
2. 不做重复提醒（`repeatRule` 保持 `'none'`），不做贪睡/稍后提醒。
3. 不做提醒音的个性化、不做免打扰时段。
4. 不做手机端本地 DB 重排的原生自启（见 §3.6，统一由 Dart 启动重排）。
5. 不做 PC 端点击气泡跳转到条目（气泡只展示标题/时间）。
6. 不抬版本号、不出包、不发布 —— 除非当轮点名（R3）。

---

## §9 版本与发布

- 源版本仍为 `1.2.20+18`；本批为功能开发，收口时是否抬到 `1.2.21+19` 与是否出包，
  按 R3 需当轮点名，本文件不预设。
- 唯一可分发包仍是 `release/fluxlog-Setup-1.2.20.exe`（23,374,856 B /
  sha16 `DB0618C577BF05C9`），本轮**不得**覆盖或重打同名包。

---

## §10 风险

| 风险 | 处置 |
|---|---|
| 加列破坏新建库/升级库等价性 | 两列都追加在 `rev` 之后，`schema_consistency_test` 兜底 |
| `build_runner` 生成物污染 diff | 只允许 `connection.g.dart` 变化，且变化局限 `$ReminderTable` |
| Windows 气泡在无托盘图标时不显示 | `NIM_ADD` 先注册再 `NIF_INFO`；失败时返回错误串而不是静默 |
| 精确闹钟权限被拒 | 降级 `setAndAllowWhileIdle` 并如实标注 `exact=false` |
| Flutter Windows 无 UIA 语义树（b78 §6.2） | 真机验收靠抓屏 + 契约行，不指望脚本点按钮 |
| 门禁跑批覆盖 `reports/task51-gate/summary.txt` | 跑后先拷副本再读 |

---

## §11 收口（2026-12-09，控制器盘上回读；数字取自当轮产物，不转抄摘要）

### §11.1 交付物

| 层 | 产物 | 关键位置 |
|---|---|---|
| 数据 | `reminder` 表追加 `notify_pc` / `notify_mobile`（追加在 `rev` 之后），schema 10→11 | `packages/core_db/lib/src/tables.dart:899` / `:905`；`migrations.dart` `currentSchemaVersion = 11` |
| 仓储 | `ReminderRepository`（`listForTarget` / `upsertForPlanItem` / `dueAt` / `markFired` / 墓碑） | `packages/core_data/lib/src/repositories.dart:2577` |
| 桌面 UI | 两个勾选框组件 + 4 个入口接线 + 调度器 | `apps/desktop/lib/src/reminders/`（5 文件）；`main.dart:259` / `:280` |
| Windows 原生 | `com.fluxlog.app/pc_notify` 的 `bubble` 方法；`Shell_NotifyIconW` + `NIF_INFO`，10 s 自删 | `apps/desktop/windows/runner/flutter_window.cpp:302` |
| Android 原生 | `com.fluxlog.app/notify` 的 `init` / `schedule` / `cancel`；AlarmManager + NotificationManager | `.../kotlin/com/fluxlog/app/MainActivity.kt:19`、`ReminderReceiver.kt`、`FluxLogNotifications.kt` |

新增测试：`packages/core_db/test/b79_reminder_notify_migration_test.dart`（3 例）、
`packages/core_data/test/reminder_repository_test.dart`（9 例）、
`apps/desktop/test/reminders/reminder_scheduler_test.dart`（7 例）。

### §11.2 门禁终值（`reports\b79-gate-run3.txt` 全文回读）

- `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `VIOLATIONS=0` / **`OUT_OF_SET=0`**
- `DESKTOP_TESTS=1661`（`DESKTOP_EXPECTED=1661`、`ATTEMPTS=1`、`RETRY=NONE`、`BASELINE=1401`、`DELTA=260`）
- `CORE_DATA_TESTS=372` / `CORE_DB_TESTS=212` / `CORE_DOMAIN_TESTS=94` / `CORE_SYNC_TESTS=38`
- 五套 analyze 全 `=VERBATIM`（desktop / core_data / core_db / core_domain / core_sync），逐项 `EXIT=0`
- `STATUS_LINES=65` / `HEAD=3227d33` / `AHEAD=0` / `GIT_EXIT=0`
- `PS1_SCANNED=778` / `PS1_NEW_NON_ASCII=0` / `PS1_ASCII_VIOLATIONS=0`
- 站点段：`SITE_PKG_COUNT=1` / `SITE_PKG_BYTES=23374856` / `SITE_PKG_SHA16=DB0618C577BF05C9` /
  `SITE_LOCAL_VERDICT=PASS` / `SITE_PUBLIC_VERDICT=PASS` / `SITE_VERSION_CHECK=PASS`
- `ANDROID_GATE=SKIP` / `SCRIPT_EXIT=0` / `RUN_AT=2026-12-09 23:45:32`（`summary.txt` mtime 同值）
- `GATE_EXCLUDED=7`：relay 类文档，与本批无关

早前 run2 的 `OUT_OF_SET=3` 已消除。根因：`reports\task51-gate.ps1` 的 B79 段只把三条新包测试
路径登记进 `$pkgAllowed`（供 `VIOLATIONS` 判），未登记进 `$patterns`（供 `OUT_OF_SET` 判）。
补登记后 run3 复跑转 0。属 AGENTS §5 第 98 条同型复发，故未新增坑条目。

### §11.3 PC 端取证链（进程内证据）

`reports\b79-pc-probe\`：

1. 以 `--data-dir=reports\b79-pc-probe\data` 启动 debug exe ⇒ 新建库；
   `PRAGMA table_info(reminder)` 尾部为 `… rev, notify_pc, notify_mobile`（独立于源码路径的
   v11 新建库证据，列顺序与 `tables.dart` 一致）。
2. `seed.py` 灌 `plan_item(b79-probe-plan-1)` + `reminder(b79-probe-rem-1, notify_pc=1,
   notify_mobile=0, remind_at=1796829865812)`。
3. 重启同一 data-dir ⇒ `last_fired_at` 由 NULL 变 `1796830000791`（终值回读）。
4. 推理链：`markFired` 只在 `pcChannel.invokeMethod<String>('bubble')` 无异常返回后才写 ⇒
   原生 `ShowBubble` / `Shell_NotifyIconW` 成功返回。

**边界**：这是「原生调用成功」的进程内证据，**不是**肉眼画面证据。

### §11.4 未验证边界

| 项 | 状态 | 原因 / 复验条件 |
|---|---|---|
| PC 气泡肉眼画面（右下角） | **已取证 = 画面未出现**（2026-12-10，非「取证缺失」） | 桌面已解锁（`OpenInputDesktop=2056` / `DESKTOP_NAME=Default`）。四段判据：提醒确实触发 → `Shell_NotifyIconW(NIM_ADD)` 三形态均 TRUE → **托盘哈希差分经像素级复核不成立** → 全屏/两角 OCR 0 命中且无新增可见顶层窗。判据链见 §12 |
| Android 到点通知真机可见 | 未取证（**未获授权**） | 设备实测：`88Y0219903000584` 现装 `com.fluxlog.app`（versionCode=18 / versionName=1.2.20 / lastUpdateTime=2026-12-09 21:13:35）；覆盖安装前须先确认签名是否一致（不一致 ⇒ 必须卸载 ⇒ 丢用户数据 ⇒ 须再次授权）。见 §12.6 |
| Android `adb shell dumpsys alarm` | 未取证（未获授权） | 同上；静态证据仅到「权限已声明 / receiver 已注册 / dex 含类」 |
| 提醒与「改时刻」联动 | 本批不做 | `day_grid.dart:2475` 的改时刻路径 `showReminder: false`，见 §8 第 1 条 |

### §11.5 遗留风险（登记，非缺陷）

1. g6 夹具不再演练 v11 加列（现验幂等性）；版本断言改读 `currentSchemaVersion` 后，
   「常量抬了但忘写迁移」这类错误抓不到。
2. 应用被强停后系统丢弃已排 alarm（本批未加 `RECEIVE_BOOT_COMPLETED`），重启靠 Dart 全量重排。
3. `setAndAllowWhileIdle` 在 Doze 下有分钟级抖动与约 9 分钟限流。
4. 通知 id 用 `id.hashCode()`，理论上有极小碰撞概率。
5. 气泡期间必然短暂存在一个托盘图标（`Shell_NotifyIconW` 的硬约束）。
6. 新语义边界：从未触发的过期提醒在下次启动仍会补弹一次（一次性语义，未加时间下界）。
7. `apps\desktop\android` 下 4 个 Kotlin/XML 文件末行无换行（纯格式，不影响构建）。

### §11.6 分发与授权（R3）

- 未抬版本（源版本仍 `1.2.20+18`）、未出安装包、未发布、未 commit。
- 唯一可分发包仍是 `release\fluxlog-Setup-1.2.20.exe`（23,374,856 B / sha16
  `DB0618C577BF05C9`）；站上三处副本一致（`SITE_LOCAL_VERDICT=PASS` /
  `SITE_PUBLIC_VERDICT=PASS`）。
- 本次 debug APK：118,593,367 B / sha16 `87919C34765FB72C`，仅构建产物，未发布。

### §11.7 写集合规（R1/R8）

- 控制器对 `apps/**`、`packages/**` 零直接修改；全部实现经 6 个 worker 子会话（W1–W6）。
- `OUT_OF_SET=0` / `VIOLATIONS=0` 为机器判据；porcelain 65 行全部落在 §4 写集表与 §11.1 清单内。
- `reports\`、`apps\desktop\lib\src\reminders\*`、`apps\desktop\test\reminders\*` 为 gitignore
  或未跟踪 ⇒ 无法用 `git diff` 归因，以 `task51-gate.ps1` 的 `STATUS_PATHS` 白名单比对为准。

---

## §12 2026-12-10 取证轮：PC 气泡肉眼取证（控制器；桌面已解锁）

> 本节为本轮**盘上回读**结果，不是摘要转抄。凡与 §11.3 / §11.4 冲突处，以本节为准。

### §12.1 环境（AGENTS §5 第 163 条的前置已满足）

- `OpenInputDesktop(0,$false,0x0001)` = **2056**（非 0）；`GetThreadDesktop` + `GetUserObjectInformationW` → `DESKTOP_NAME=Default` ⇒ 桌面已解锁且在 **Default 桌面**。
- `PrimaryScreen` = **2194×1234**；`Shell_TrayWnd` rect = **0,1186,2194,1234**（**底部** 48 px 高）。
- 屏幕被一个全屏浏览器窗口盖满 ⇒ `CopyFromScreen` 拍到的通知区是纯白 ⇒ 一律走 `PrintWindow(hwnd,hdc,2)`。

### §12.2 判据链（四段，逐段附证据）

| # | 判据 | 实测 | 结论 |
|---|---|---|---|
| 1 | 提醒**确实触发** | 探针库 `reports\b79-pc-probe\data\fluxlog.db` 的 `reminder` 行 `last_fired_at` 由 `None` → `1796878449814`（启动后约 5 s） | **成立** |
| 2 | `Shell_NotifyIconW(NIM_ADD)` **调用成功** | 独立探针 `reports\b79-shell-bubble-probe.ps1` 用与应用**完全相同的 `NOTIFYICONDATAW` 布局**（实测 `cbSize=976`）直调，三种 owner 窗形态 —— A `HWND_MESSAGE`（= B79 现状）/ B 隐藏顶层窗 / C WinForms 真实顶层窗 —— **`NIM_ADD` 全部返回 TRUE（ERR=0）**，`NIM_DELETE` 亦 TRUE | **成立** |
| 3 | 通知区**是否出现我们的图标** | 帧哈希差分曾判 `VERDICT=TRAY_CHANGED`（基线 `6A9827712F0C96D7` → 运行中 `19618FEEA8648C7A`，连续 55 帧命中）；**但像素级复核不成立**：差分区只有 **1579–1648 × 7–47 px**，放大帧 `traydiff-base.png` / `traydiff-changed.png` 显示内容是「**另一枚无关图标的半透明悬停瓦片消失**」；托盘里那枚 Flux 图标**在基线帧里就已存在**，属用户已装的正式版 1.2.20（`D:\Program Files\fluxlog\fluxlog.exe` PID 19724 / 36848 在跑） | **不成立（订正上一轮结论）** |
| 4 | 横幅**画面是否渲染** | 全屏截屏 + 右下角 1000×420 两角裁剪 + WinRT OCR（`reports\task17-ocr.ps1`）对种子词 `B79` / `bubble` / `probe` **0 命中**（`OCR_SCANNED=22` / `OCR_HITS=0`）；`BALLOON_WINDOWS_SEEN=49` / `BALLOON_WINDOWS_WITH_INK=42` 全是既有窗口（`Windows.UI.Core.CoreWindow` = Windows「设置」应用停在「通知」页、`Windows.UI.Composition.DesktopWindowContentBridge` 等）；探针三变体 `NEW_WINDOW_COUNT` = A **0** / B 2（均为不可见）/ C **0** ⇒ **无新增可见顶层窗** | **不成立** |

⇒ **PC 气泡的终判：调用链成功（触发 → 落库 → Win32 API），画面不渲染（横幅 UI 段缺席）。**
⇒ 第 3 段的教训已入 AGENTS §5 第 **171** 条：哈希差分只给线索，结论必须由差分 bbox + 放大帧肉眼复核给出。

### §12.3 坐实的真实缺陷：Dart 侧静默失败（**须 worker 修，控制器不得改 `apps\**`**）

- `apps\desktop\lib\src\reminders\reminder_scheduler.dart` L104–145：`tick()` 调
  `pcChannel.invokeMethod<String>(kPcNotifyBubbleMethod, {...})` 后**直接丢弃返回值**，随后无条件 `markFired`。
- `apps\desktop\windows\runner\flutter_window.cpp` L302–353 `ShowBubble` 失败时返回字符串
  `"ERR:shell_notify_icon"`（**不抛异常**），L156 `result->Success(ShowBubble(...))` ⇒ 原生失败在 Dart 侧
  **与成功完全无法区分**，DB 仍照写 `last_fired_at` ⇒ **失败被吞掉**。
- 修复方向（派工口径）：① Dart 侧任何 `invokeMethod` 的返回值都必须检查，`ERR:` 前缀按失败处理
  （记日志 / 上抛）；② 原生侧失败改走 `result->Error(...)`，不再用字符串表达失败；
  ③ 回归判据 = 新增用例证明 `ERR:*` 不再被当成成功。
- 本轮**未**修改任何 `apps\**` / `packages\**` 文件（R1）。

### §12.4 归因：已排除 vs 未排除（下一轮主线）

已排除：**(a)** `Shell_NotifyIcon` 调用失败；**(b)** 通知服务停摆（`WpnService` / `WpnUserService_*`
全 Running / Automatic）；**(c)** AUMID 未注册或被禁用（`HKCU\Software\Classes\AppUserModelId\com.fluxlog.app`
存在且 `DisplayName=FluxLog`；`Notifications\Settings\com.fluxlog.app` 的 `Enabled=NA` = 缺省开启）；
**(d)** `HWND_MESSAGE` 宿主导致失败（三形态对照全通）。

未排除：**(e)** Windows 横幅策略 / 专注助手抑制（`UserNotificationHost` 进程未运行；
`Windows.ActionCenter.SmartOptOut` 缺省）；**(f)** 全屏浏览器盖住通知区导致横幅无处可渲染；
**(g)** `NIIF_INFO` 路径在 Win11 需改用 WinRT Toast API。

⇒ **下一步装置（已设计，本轮未做）**：`reports\b79-winrt-toast-probe.ps1`
（PowerShell 5.1 + WinRT `ToastNotificationManager.CreateToastNotifier('com.fluxlog.app')`，AUMID 与应用一致）。
判别力：**能出 Toast ⇒ 归因落到 (g)**（`NIIF_INFO` 路径在本机失效 ⇒ 修复方向 = 改走 WinRT Toast）；
**不能出 ⇒ 归因落到 (e)/(f)**（环境 / 策略层，非代码缺陷）。本轮因调用预算与 R3 边界未执行。

### §12.5 本轮新增取证装置（全部在 `reports\`，控制器写集内）

| 文件 | 作用 | 自检 |
|---|---|---|
| `reports\b79-pc-bubble-capture.ps1`（v3，16,943 B） | 起 debug 实例 → 到点触发 → 抓帧 + OCR | ASCII / CRLF / 无 BOM / `PARSE_ERRORS=0` |
| `reports\b79-shell-bubble-probe.ps1` | 三种 owner 窗形态直调 `Shell_NotifyIconW` 对照 | 同上 |
| `reports\b79-tray-icon-capture.ps1` | 托盘 `PrintWindow` 帧哈希差分 | 同上 |
| `reports\b79-pc-bubble\traydiff-base.png` / `traydiff-changed.png` | 差分区 282×144 放大对照帧（肉眼复核用） | — |

`reports\task57-ps1-ascii-scan.ps1` 实测（盘上回读）：`PS1_SCANNED=781` / `PS1_NON_ASCII_TOTAL=62` /
`PS1_ASCII_CLEAN=719` / `PS1_NEW_NON_ASCII=0` / `PS1_ASCII_FLIPPED=0` / `PS1_RESOLVED=0` /
`PS1_MISSING_FROM_BASELINE=0` / **`PS1_ASCII_VIOLATIONS=0`** / `PS1_BASELINE_SHA16=5247D49A400CC3F9`。
本轮新增的 8 条工具坑已入 AGENTS §5 第 **164–171** 条。

### §12.6 本轮未做 / 未验证

1. **全量门禁未重跑**（§12 收尾时口径）：产品代码零改动 ⇒ 期望值 desktop 1661 / core_data 372 /
   core_db 212 / core_domain 94 / core_sync 38 未变；唯一影响面是 `PS1_SCANNED` 778→781 且
   `PS1_ASCII_VIOLATIONS=0` 已实测。**发版前仍须按 handoff §11 复跑一次全量门禁**。——
   **已于 2026-12-10 14:54 复跑并 PASS（期望值改为 desktop 1664），见 §14。**
2. **Android 真机取证未授权**：设备 `88Y0219903000584`（TAS-AL00，Android 12）实测现装
   `com.fluxlog.app`（`versionCode=18` / `versionName=1.2.20` / `lastUpdateTime=2026-12-09 21:13:35`）；
   覆盖安装前**须先确认签名一致**（不一致 ⇒ 必须卸载 ⇒ 丢用户数据 ⇒ 须再次授权）。
3. 未抬版本、未出包、未站内替换、未 git tag / Release、**未 commit**（R3）。
4. B78 §6 七条未验证边界本轮未动。
5. 未做 WinRT Toast 对照探针（§12.4 的下一步装置）。 —— **已于 2026-12-10 归因轮补做，见 §13。**

## 13. 归因轮（2026-12-10）：PC 横幅为何不显示 —— 坐实「Windows 全屏静音」

### 13.1 探针四代与判据演进

| 版本 | 文件（均在 `reports\`） | 判据 | 结论 |
|---|---|---|---|
| v1 | `b79-winrt-toast-probe.ps1`（10,966 B） | `ToastNotification::new($xmlString)` + 像素差分 | **判据缺陷，结论作废**（留档不删，R4）：PS 5.1 的 WinRT 投影不做 String→XmlDocument，构造失败却仍打印 `TOAST_SHOWN`；差分区无空白对照，底右被全屏视频占满 ⇒ 差分 = 视频帧滚动 |
| v2 | `b79-winrt-toast-probe2.ps1`（17,564 B） | 修 XML 构造（`XmlDocument`+`LoadXml`）+ 空白噪声底 + 全帧 OCR 硬判据 + 环境取证 | 投递成功、入库成功、**横幅 0 命中**；差分形状证明底右变化来自短视频在播 |
| v5 | `b79-banner-host-probe.ps1`（6,508 B） | 投递后 3 秒轮询全部顶层窗（每 300 ms）+ 1 s / 5 s 全帧 OCR | **不创建任何横幅宿主窗**；`UIToastWnd` 存在但 rect=`-18286,-18286,-18128,-18260`（离屏不可见） |
| v6 | `b79-toast-render-discriminator.ps1`（6,679 B） | 三 AUMID 对照：S1 微软商店 / S2 计算器 / F1 `com.fluxlog.app` | **三例全 0**：`TOAST_SHOWN` 均成功、`NEW_WINDOWS=0`、`MARKER_HITS=0` ⇒ 与 fluxlog 无关，是**会话级横幅惰性** |

### 13.2 三重证据（同一现象，三条独立通道）

1. **投递成功**：`Microsoft-Windows-PushNotification-Platform/Operational` 事件 **id 3153**「Toast with notification tracking id 4484 is delivered to com.fluxlog.app on session 1」（30 分钟窗口 AUMID 计数 `com.fluxlog.app x16`）。
2. **完整入库**：Action Center 库 `%LOCALAPPDATA%\Microsoft\Windows\Notifications\wpndatabase.db`（**真名 `wpndatabase.db`，不是 `wpdatabase.db`**；须连 `-wal`/`-shm` 一起复制）查得 5 条探针 Toast 的完整 XML（`Notification` 表 rowid 1958–1962，`Payload` 列即原始 toast XML）。
3. **横幅不渲染**：五张全帧（base/control/T0/T1/T2）对 `B79 WinRT toast probe` / `tag=T0` / `tag=T1` / `tag=T2` **marker 命中全 0**；投递后 3 秒内**零新增顶层窗**。

⇒ **通知被完整生成、投递、入库，却从未在屏幕上渲染出横幅。**

### 13.3 归因坐实：Windows「全屏时静音通知」

注册表取证（`HKCU\Software\Microsoft\Windows\CurrentVersion\Notifications\QuietHours`）：

```
FullScreenProcess     = WeChatAppEx.exe
QuietHoursServiceState = 0
```

本机当前有 **11 个 `WeChatAppEx.exe` 进程在跑**（微信在播视频，底右整块被其占据 ⇒ v2 差分形状的来源）。Windows「减少干扰 → 全屏应用时静音通知」规则因此生效：**toast 仍投递、仍入库 Action Center，但横幅被静音 ⇒ 既不显示、也不创建横幅宿主窗**。

配套排除项（均已实测为空/不适用）：

- 策略键 `HKCU\ / HKLM\...\Policies\...\Notifications` **缺失**；
- 无「勿扰已开」证据（`QuietHoursServiceState=0`）；
- `com.fluxlog.app` **已在** `HKCU\Software\Classes\AppUserModelId` 注册（与 `com.actlog.actlog` / `com.practiclog.practiclog` 并列，共 6 个）；
- `Notifications\Settings\com.fluxlog.app`：`Enabled`（NOTIFIER_SETTING=**Enabled**）、`LastNotificationAddedTime` 随探针推进、`PeriodicNotificationCount` 7→9→11。

⇒ **(e)「环境/策略层抑制」坐实；(f)「焦点/前台」可排除（横幅不依赖前台焦点，投递链路完整）；(g)「Toast 通道本身不通」可排除（投递 + 入库均成功）。**

### 13.4 对产品结论的影响

1. **PC 气泡不显示在本机不是 fluxlog 的 bug** —— 是 Windows 全屏静音。**改走 WinRT Toast 也躲不掉**（同一规则对所有 AUMID 生效，v6 的 S1/S2 对照为证）。
2. **但 B79 坐实的静默失败缺陷是真的，仍然必须修**：原生失败被 Dart 记为「已触发」并写库 ⇒ 用户永远看不到提示、也永远查不到原因。修它让**失败可观测、可重试、可留痕**，与「本机能否显示」无关。
3. **验收口径必须改**：Windows 上「PC 提醒可见」的判据不能是「屏幕出现横幅」，只能是 **① 宿主窗出现或通知中心入库 ② Dart 侧拿到原生返回值 ③ 失败时 `last_fired_at` 不推进**。真正的「横幅可见」验收必须挑**没有全屏应用**的时刻复测。
4. 若产品要「横幅被静音也不丢提醒」，**WinRT Toast（入 Action Center）比 NIIF 气泡更可靠** —— 气泡被静音时什么都不留，Toast 至少在通知中心留痕。

### 13.5 本轮未做 / 未验证

1. **因果链最后一环未验证**：没有在「无全屏进程」的时刻复测过 toast 横幅（关闭微信视频 / 退出微信即可复测；**未擅自结束用户微信进程**）。故「全屏静音 = 横幅缺失的原因」目前是**强相关 + 机制吻合**，不是受控实验的最终确证。
2. **worker 修复已验收（门禁数字齐、鉴别力已反证）**：派工 task `bg_611ae553-4e4b-4f2e-be59-449e8eccd8e8` 于 2026-12-10 **14:22 收工（succeeded）**，A1–A5 **全部实测通过** —— 四包 analyze 逐字 `No issues found!`；desktop 全量 **`+1664: All tests passed!`**（基线 1661 + 新增 3，exit 0）；`flutter build windows --debug` ⇒ `√ Built build\windows\x64\runner\Debug\fluxlog.exe`（EXIT=0）；两个 Dart 文件 `BOM=False CRLF=0 print(=0`；`git status --porcelain -uall` 仍 **67 行**、无新增路径。**鉴别力已反证**：worker 临时把判定短路过 `if (false)` ⇒ 两条失败用例变红（`+8 -2`），再叠加「catch 不 continue」⇒ 三条失败用例全红（`+7 -3`），**两处已逐字恢复并复核**。控制器只读核对契约 **C1–C4 全部满足**：① 原生 `ShowBubble` 成功返回字面 `"OK"`（`flutter_window.cpp` L368），失败经 `result->Error(code, "PC reminder bubble could not be delivered")`（L172）、坏参数走 `result->Error("bad_args", ...)`（L153）；② Dart 侧 `if (reply != 'OK')` 才判失败（L140）；③ 失败写 `debugPrint('b79.reminder.pc.failed=<id> reply=...')`（L145）；④ 失败**不**写 `last_fired_at`，`markFired` 只在成功分支（L150）；5 条鉴别性测试齐备（`ERR:shell_notify_icon` / 原生回 `null` / 原生抛 `PlatformException` / `MissingPluginException` 不冒泡且只试一次 / 到点弹一次不重复）。**未做的只剩装机界面验收与发布裁决。**
3. **全量门禁已于 2026-12-10 14:54 复跑并 PASS**（`GATE_VERDICT=PASS` / `GATE_FAILURES=0`；`DESKTOP_TESTS=1664` = 期望 1664；core_data 372 / core_db 212 / core_domain 94 / core_sync 38；五路 analyze 全 `VERBATIM`；`VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`；`STATUS_LINES=67` / `HEAD=3227d33` / `AHEAD=0`）—— **详见 §14**；原先「未重跑」的口径以本条为准。
4. Android 真机取证仍未授权；未抬版本、未出包、未站内替换、未 git tag / Release、未发布 APK、**未 commit**（R3）。

## 14. 门禁复跑轮（2026-12-10 14:54）：从 FAIL 修到 PASS

### 14.1 首次复跑 FAIL（6 项）的根因 = 装置/环境，不是代码

`reports\task51-gate.ps1 -ExpectDesktopTests 1664` 首次复跑判 `GATE_VERDICT=FAIL` / `GATE_FAILURES=6`，
失败项：`desktop.analyze:EXIT=69 / ANALYZE=NO`、`desktop.test:EXIT=69 / RESULT=UNKNOWN / COUNT=-1`（期望 1664）、
`OUT_OF_SET=1` ⇒ `OUT_OF_SET_PATH: docs/handoff-b79-20261209.md`。

`reports\task51-gate\desktop.analyze.txt` 全文只有 5 行，末尾是：

```
ClientException with SocketException: 远程计算机拒绝网络连接。 (OS Error: ..., errno = 1225),
  address = 127.0.0.1, port = 64042, uri=https://pub.flutter-io.cn/api/packages/http/advisories
Failed to update packages.
```

⇒ **desktop 段死在 `pub get`，与本轮代码无关**。根因是**进程环境变量代理**：`ALL_PROXY` / `http_proxy` /
`https_proxy` / `HTTP_PROXY` / `HTTPS_PROXY` 全部指向 `http://127.0.0.1:49183`，该 CC_HAHA 代理程序
**当前未运行** ⇒ 端口被拒；`netsh winhttp` 仍是 Direct、注册表 `ProxyEnable=0`，故障只在环境变量这一层。
清掉这 5 个变量后 `Invoke-WebRequest https://pub.flutter-io.cn/api/packages/http/advisories` 返回 **200**。

### 14.2 装置修复（只改装置，不改判据）

`reports\task51-gate.ps1` 三处改动（控制器写集 `reports\`，合法）：

| 位置 | 改动 |
|---|---|
| L148 `desktop.analyze` | `@('analyze')` → `@('analyze', '--no-pub')` |
| L156 `$desktopTestArgs` | `@('test', '--reporter', 'compact', '--concurrency=4')` → `@('test', '--no-pub', '--reporter', 'compact', '--concurrency=4')` |
| L450 `$patterns` | 在 `'docs/handoff-ledger-b9*',` 之后插入 `  'docs/handoff-b79-*',`（锚点唯一，ANCHOR_COUNT=1） |

**期望值与判据一个字没松**：desktop 期望 1664 = worker 实测的真实用例总数，不是为过门禁而调。

**自伤与撤回**：第 2 步用 `$t.Replace("@('analyze')", ...)` **全量替换**，连带把 core 四包的
`dart analyze`（L173）也加了 `--no-pub`（`dart analyze` 不认该参数）⇒ 已按行号定位定向撤回，撤回后回读
`L173` 为 `@('analyze')`；脚本自检 `NON_ASCII=0 / BOM=False / CRLF=1577 / BARE_LF=0 / PARSE_ERRORS=0`，
全文 `--no-pub` 命中 **2** 处（L148 + L156）。

### 14.3 复跑结果（PASS）

```powershell
$env:http_proxy=$null; $env:https_proxy=$null; $env:ALL_PROXY=$null; $env:HTTP_PROXY=$null; $env:HTTPS_PROXY=$null
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\00selfmade\fluxlog\reports\task51-gate.ps1' -ExpectDesktopTests 1664 *>&1 | Out-File -FilePath 'F:\soft\00selfmade\fluxlog\reports\b79-gate-rerun2.txt' -Encoding utf8
```

`reports\task51-gate\summary.txt`（RUN_AT=2026-12-10 14:54:31）关键行：

```
GATE_VERDICT=PASS
GATE_FAILURES=0
DESKTOP_TESTS=1664
DESKTOP_TEST_ATTEMPTS=1
DESKTOP_TEST_RETRY=NONE
DESKTOP_BASELINE=1401
DESKTOP_DELTA=263
DESKTOP_EXPECTED=1664
CORE_DATA_TESTS=372
CORE_DB_TESTS=212
CORE_DOMAIN_TESTS=94
CORE_SYNC_TESTS=38
DESKTOP_ANALYZE=VERBATIM
CORE_DATA_ANALYZE=VERBATIM
CORE_DB_ANALYZE=VERBATIM
CORE_DOMAIN_ANALYZE=VERBATIM
CORE_SYNC_ANALYZE=VERBATIM
VIOLATIONS=0
OUT_OF_SET=0
PS1_ASCII_VIOLATIONS=0
```

站点侧：`SITE_VERSION_CHECK=PASS`，唯一可分发包 `fluxlog-Setup-1.2.20.exe` 23,374,856 B /
SHA256 `db0618c577bf05c91b3d1880f62b660b86caacb0c54aa929ae3f47a5383fc40d`，本地 staging / 本地副本 /
公开站三份**逐字一致**；`ANDROID_GATE=SKIP`。`STATUS_LINES=67` / `HEAD=3227d33` / `AHEAD=0`
⇒ **无 commit、无版本抬升、无出包**。

### 14.4 本轮仍未做 / 未验证

1. **R3 未授权项全部仍未动**：未抬版本、未出包、未站内替换、未 git tag / GitHub Release、未发布 APK、**未 commit**。
2. **Android 真机取证未授权**：设备 `88Y0219903000584` 仍离线。
3. **因果链最后一环未受控验证**：需在无全屏应用的时刻复测横幅（**未擅自结束用户微信进程**）。
4. **装机界面验收未做**：worker 的 Debug exe（`apps\desktop\build\windows\x64\runner\Debug\fluxlog.exe`）未做真实提醒的界面验收。
5. **B78 §6 七条未验证边界未动**。

## 15. 因果链最后一环复测轮（2026-12-10 15:13）+ 最终树门禁复跑（2026-12-10 15:27）

### 15.1 本轮做了什么（自足版）

**背景**：§14 收口后「静默失败」缺陷已修并过门禁（desktop 1664），但**产品问题本身**——「PC 提醒触发时到底弹不弹气泡/横幅」——只做到「原生调用链成功」，**画面层从未被证实**。§13 归因轮给出的结论是「Windows 全屏时静音通知」，该结论依赖注册表 `QuietHours\FullScreenProcess = WeChatAppEx.exe`。§14 §14.4 第 3 条把「因果链最后一环」列为唯一未受控验证项：**需要在无全屏应用的时刻复测横幅**，且**不得擅自结束用户微信进程**。

本轮（控制器自跑，**零产品代码改动、零装包、零发布**）做了三件事：

1. 跑最终树全量门禁并回读最终判决；
2. 在**当前没有任何独占全屏应用**的时刻复测 PC 气泡；
3. 给 OCR 判据补**灵敏度对照**，把「0 命中」这件事本身的合法性做实。

**装置**（全部新建于 `reports\b79-retest-nofs\`，纯 ASCII / CRLF / 无 BOM 自检通过）：

- `seed.py`：SQLite 播种，参数化 db 路径 / id / title，插 1 条 plan_item + 1 条 reminder（`notify_pc=1`、`notify_mobile=0`、`remind_at=now-5s`、`last_fired_at=NULL`）。
- `probe.ps1`（7,681 B）：起真实 app（`--data-dir=` 指向 `reports\` 内私有目录，stdout/stderr 重定向落盘）→ 等 db 就绪 → 播种 → 每 tick 轮询 `last_fired_at` + 抓底栏 PNG + 枚举全部顶层窗 → 杀 app → 汇总。
- `diff.py`（PIL 帧间差分）、`crop.py`（聚焦矩形像素判据 + 亮度）。
- `ocr-control\`：OCR 灵敏度对照（`ctrl-px12/16/20` + 两个 0.5715 下采样变体），走同一 `reports\task17-ocr.ps1` 通道。
- 运行产物：`reports\b79-retest-nofs\20261210-151303\`（`probe-report.txt`、`app-log.txt`、`app-stdout.txt`、`app-stderr.txt`、`data\fluxlog_startup.log`、`frames\` 77 张 PNG / 6,616,082 B、`windows-baseline.txt`、`popup-rect-006*.png`）。

### 15.2 实测结果（6 条）

#### 15.2.1 气泡投递成功 —— 该缺陷修复的首次运行时验收

盘上读数（`reports\b79-retest-nofs\20261210-151303\probe-report.txt`）：

```
SEED: REM_ROW={'id': 'b79-nofs-rem-1', 'remind_at': 1796886800941, 'notify_pc': 1, 'notify_mobile': 0, 'last_fired_at': None}
FIRED_AT=15:14:22 TICK=57 LAST_FIRED_AT=1796886861578
FINAL_ROW=b79-nofs-rem-1|1796886800941|1|0|1796886861578
```

推理链（判据打在运行时产物上，不是源码推断）：修复后的 `apps\desktop\lib\src\reminders\reminder_scheduler.dart` L140 `if (reply != 'OK') { ... continue; }`，`markFired` 只在成功分支 L150 执行 ⇒ **`last_fired_at` 非空 ⇒ 原生返回的恰为字面 `"OK"`** ⇒ `Shell_NotifyIconW` 在真实 app 进程内**投递成功**。此前该修复只有单元测试覆盖，**本条是首次真机运行时验收**。

app 启动日志正常：`data\fluxlog_startup.log` ⇒ `taskbar.aumid ok hr_aumid=0 id=com.fluxlog.app`、`tray ready icon=assets/tray_icon_light.png`、`window shown`。

#### 15.2.2 旧归因的前提被证伪：当前没有任何独占全屏应用

枚举全部顶层窗实测：所有 `WeChatAppEx.exe` 窗口 `IsWindowVisible=False`（尺寸 0×0 / 464×347 / 700×640 / 1646×870）；占满屏幕的是 explorer 的 Progman、`TextInputHost`（0,0,2194,1234）与多个**最大化**窗口（Edge / MiniMax Code / FluxFile / 设置）。

⇒ 注册表 `QuietHours\FullScreenProcess = WeChatAppEx.exe` 只记录「最后进入全屏的进程名」，是**陈旧记录**，**不能**据此判断当前是否处于全屏静音状态（§5 第 187 条）。

⇒ **§13.3 的归因前提在当前时刻不成立**。不改写上轮结论，只如实并列新证据并**降级**。

#### 15.2.3 「横幅未渲染」只能记为「未验证」，不能记为「已否证」——判据无鉴别力

本轮补的 OCR 灵敏度对照（`reports\b79-retest-nofs\ocr-control\ocr-control-result.txt`）：

```
FILE=ctrl-px12.png VERDICT=HIT_bubble
FILE=ctrl-px16-scaled.png VERDICT=MISS
FILE=ctrl-px16.png VERDICT=HIT_bubble
FILE=ctrl-px20-scaled.png VERDICT=HIT_bubble
FILE=ctrl-px20.png VERDICT=HIT_bubble
```

⇒ 本机 OCR 在**原生分辨率**下 12 px 就能读出标记词；按 175% 缩放比例 0.5715 下采样后 **16 px 读不出、20 px 读得出**。

本轮抓屏用的是 `CopyFromScreen(0,0,2194,1234)`（DPI 虚拟化 ⇒ 3840→2194 下采样，§5 第 176 条）⇒ **气泡级小字在该分辨率下根本读不出** ⇒ 「底栏 OCR 标记词 0 命中」是**判据失效**，不是现象（§5 第 188 条）。

另：上一轮所谓的「阳性对照」（对 `reports\b79-pc-probe\` 帧重跑 OCR）是**伪对照** —— `frame-*.png` 每张仅 **1,132 B**（近乎空白），标记词 `B79 bubble probe` 只存在于 `seed.py` 的 title 字段（DB 里的提醒标题），**不是画在屏上的对照字样**（§5 第 189 条）。

#### 15.2.4 触发时刻确有可观测变化，但不足以判定为气泡

- 底栏 OCR 行数在触发点跃变：strip-0051..0055 = **7 行**（安静基线）→ 0056/0057 = **21 行** → 0058/0059 = 14 → 0060 = 9 → 0061..0064 = 21 → 0065..0067 = 18；标记词 `NOFS|RETEST|B79` 在所有帧 **0 命中**（但按 15.2.3，该 0 命中**不构成**「没出现」的证据）。
- explorer 侧在触发后出现新顶层窗（全部 `Xaml_WindowedPopupClass`「主机弹出窗口」，pid 13772）：T=47 rect `0,0,0,0`；T=66 rect `907,1141,1034,1182` visible=True；T=67 rect `903,1141,1030,1182`。⇒ 该类窗是 Win11 通知横幅宿主的**候选特征**。
- 但 `crop.py` 对该矩形的聚焦判据是 `WIN_DIFF=0`（**每个 tick 都为 0**）+ `WIN_BRIGHT=255.0` ⇒ 该矩形是**最大化的「设置」窗口的纯白内容**，**不是**画出来的气泡（§5 第 186 条）。

#### 15.2.5 整条底栏像素差分无鉴别力

连续帧 diff 动辄 **10 万+ 像素**，底右被短视频 / 悬浮层持续冲刷 ⇒ 差分只能作辅证（与 §5 第 173 条同款要求）。

附带坑：`debugPrint` 输出**不进** app 的 stdout / stderr（实测 stdout 只有 Dart VM service 一行、stderr 只有 Impeller / libpng 警告）⇒ 取 Dart 侧日志须另找通道（§5 第 190 条）。

#### 15.2.6 最终树全量门禁复跑 = PASS（RUN_AT=2026-12-10 15:27:57）

跑批前处置（用户本轮点名）：清 5 个代理环境变量（`ALL_PROXY` / `http_proxy` / `https_proxy` / `HTTP_PROXY` / `HTTPS_PROXY`；根因 = 死代理 `127.0.0.1:49183`）+ `apps\desktop\build\test_cache\build` 经 `Rename-Item` 改名为 `build_stale_20261210-150924`（坑 178：`Move-Item` 被安全策略拦）。

**装置核查（本轮开工第一步，用户点名）**：`reports\task51-gate.ps1` 全文 `--no-pub` 命中 **2 处** —— L148 desktop analyze、L156 desktop test；**L173 的 core 四包 `dart analyze` 仍是 `@('analyze')`，未被误伤**；白名单已覆盖 `docs/handoff-b79-*` / `docs/b79-*` / `reports/b79-*` / `packages/core_db/test/b79_reminder_notify_migration_test.dart` ⇒ `OUT_OF_SET` 预期仍为 0 ⇒ **本轮未改脚本**。

判决（`reports\task51-gate\summary.txt`）：

| 判据 | 值 |
|---|---|
| `GATE_VERDICT` / `GATE_FAILURES` | `PASS` / `0` |
| `DESKTOP_TESTS` / `DESKTOP_EXPECTED` | `1664` / `1664` |
| `DESKTOP_TEST_ATTEMPTS` / `DESKTOP_TEST_RETRY` | `2` / `ATTEMPT2` |
| core_data / core_db / core_domain / core_sync | `372` / `212` / `94` / `38` |
| analyze（desktop + core 四包） | **5/5 逐字 `No issues found!`**（VERBATIM） |
| `VIOLATIONS` / `OUT_OF_SET` | `0` / `0` |
| `PS1_SCANNED` / `PS1_NEW_NON_ASCII` / `PS1_ASCII_VIOLATIONS` | `786` / `0` / `0` |
| `STATUS_LINES` / `HEAD` / `AHEAD` / `GIT_EXIT` | `67` / `3227d33` / `0` / `0` |
| `SITE_VERSION_CHECK` | `PASS`（唯一可分发包 `fluxlog-Setup-1.2.20.exe` 23,374,856 B / SHA256 `db0618c577bf05c91b3d1880f62b660b86caacb0c54aa929ae3f47a5383fc40d`，本地 staging / 本地副本 / 公开站三份逐字一致） |
| `ANDROID_GATE` | `SKIP` |

**attempt1 的红项（留证）**：`apps\desktop\test\timeline_plan_detail_test.dart` 第 9/10/11/12 条 `did not complete`（1660/1664），属**既有并发 flake 签名**；脚本内建有界重试（上限 3 次），attempt2 尾行逐字 `06:37 +1664: All tests passed!` ⇒ **期望值与判据一字未松**。

**指纹漂移**：门禁在**开跑时刻**采样 `git status`；`.gitignore` L57 忽略整个 `reports/`（验收证据不入库）⇒ 本轮新增的 `reports\b79-retest-nofs\*` 取证产物**不进入** `STATUS_LINES`（盘上实测仍为 **67**）。漂移只发生在 `AGENTS.md` 自身：门禁记的 `FP_AGENTS_MD=AGENTS.md|433865|88F501DC6FC23B59` 已因本轮 §5/§7.0 回写而失效 ⇒ 由下一棒完整跑批覆盖，属**预期漂移**，不是写集越界。

### 15.3 结论与影响（对产品结论）

1. **「静默失败」缺陷已闭环**：修法 + 单测 + **真实进程运行时验收**三者齐备。
2. **「气泡不显示」的归因链未闭环，且旧归因的前提已被证伪**：当前无独占全屏应用 ⇒ 「Windows 全屏时静音通知」不是当前时刻的解释；「横幅从未渲染」因判据失效而**降级为「未验证」**。
3. **数据口径更正**：§13.3 / §13.4 / §14 与 `AGENTS.md` §7.0 首条中，基于「0 像素 marker / 0 命中」的结论一律**降级为「未验证」**；已就地加降级标注（`AGENTS.md` §7.0 首条 + 本节）。

### 15.4 本轮仍未做 / 未验证

1. **横幅是否真的画出仍未验证**：本轮只确证「原生投递成功」与「触发时刻底栏有可见变化（OCR 行数 7→21）」，**不可确证**「气泡文字出现在屏幕上」。遮挡源 = 最大化的「设置」窗口 + 底右短视频持续冲刷。
2. **本轮未在「设置」窗口不遮挡、底右安静的时刻复测**。
3. **Android 真机取证未授权**：设备 `88Y0219903000584` 仍离线。
4. **装机界面验收未做**：真实提醒在正式安装版上的界面表现仍未看过。
5. **R3 未授权项全部未动**：未抬版本、未出包、未站内替换、未 git tag / GitHub Release、未发布 APK、**未 commit**（工作树仍 67 行未提交）。
6. **B78 §6 七条未验证边界未动**。

### 15.5 下一步（按优先级）

1. **给 PC 气泡找一个有鉴别力的判据，再复测一次**（最高优先，直接闭合因果链）：DPI-aware 抓物理 3840×2160（`SetProcessDpiAwarenessContext(-4)`）**或**直接用 `PrintWindow(hwnd,hdc,2)` 抓横幅宿主窗；判据须带**真阳性对照**（把标记词按气泡字号画在屏上先 OCR 一次做灵敏度基线）。
2. **复测前先清理遮挡**：最小化覆盖任务栏上方区域的「设置」窗口，并避开底右短视频；只动窗口位置，不动用户数据。
3. **Android 真机取证**：需用户当轮点名授权装包 + 插回设备 `88Y0219903000584`。
4. **抬版本 / 出包 / 站内发布 / git tag / GitHub Release / commit**：全部需用户当轮点名（R3）。
5. 装机界面验收（出包后）。

### 15.6 落盘清单（本轮新增）

- 取证装置：`reports\b79-retest-nofs\seed.py` / `probe.ps1` / `diff.py` / `crop.py` / `ocr-control\ctrl-*.png`
- 取证产物：`reports\b79-retest-nofs\20261210-151303\probe-report.txt` / `app-log.txt` / `app-stdout.txt` / `app-stderr.txt` / `data\fluxlog_startup.log` / `frames\*.png`（77 张）/ `windows-baseline.txt` / `popup-rect-006*.png`
- OCR 对照：`reports\b79-retest-nofs\ocr-control\ocr-control-result.txt`
- 门禁产物：`reports\task51-gate\summary.txt`（RUN_AT=2026-12-10 15:27:57）/ `reports\b79-gate-final-tree.txt` / `reports\task51-gate\desktop.test.attempt1.txt`（flake 留证）
- 台账：本文件新增 §15；`docs\handoff-b79-20261209.md` 新增 §16；`AGENTS.md` §5 补第 **185–190** 条、§7.0 补最终树门禁条目 + 因果链复测条目 + 首条降级标注
- **过程注记（诚实登记）**：本轮编辑 `AGENTS.md` **未先落字节级备份**，违反 §5 坑 99 的前置要求；编辑后已补做结构校验 —— `## 5 / ## 6 / ## 7 / ### 7.0 / ## 8` 与 `<!-- BEGIN/END RELAY-PORT -->` 标记行号齐全（331 / 559 / 579 / 620 / 698 / 710 / 746）、全文 LF、无 BOM、§5 新增第 185–190 条逐条在位、文件 747 行 / 440,554 B ⇒ **未损坏**，但备份缺失这一事实登记在案
