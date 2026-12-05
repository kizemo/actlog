// =============================================================================
// 移动端首屏（B58 W1）
// =============================================================================
// 三个 tab + 单列布局，411 dp 宽可完整使用：
//   1. today   今日概览：今日条目数 / 最近条目 / 习惯打卡（可勾选）
//   2. records 记录：近 7 天真实条目流，下拉刷新
//   3. capture 快速记一条：输入 → 写库 → 回读（证明「能记」）
//
// 三条纪律：
//  * 不 import `window_manager` / `tray_manager` / `desktop_shell.dart`；
//  * 数据一律从 `core_data` 仓储读，没有硬编码假数据；
//  * 任何一排都**不写死高度** —— 底栏用 Row + 内在高度，正文用 ListView，
//    这样 200% 字号下也不会出 `RenderFlex overflowed`。
//
// 首屏真正构建完成后打印一次 `b58.mobile.ready=...`（设备门禁的判据）。
// =============================================================================

import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../providers.dart';
import 'mobile_data.dart';
import 'mobile_strings.dart';

/// 移动端启动日志文件名。
///
/// 与 `desktop_shell.dart` 的 `kStartupLogName` 必须同名：设备取证只看
/// `<数据目录>/actlog_startup.log` 这一个文件。这里不能直接 import 那个常量
/// —— 那个文件 import 了桌面插件（派工书 §2.4 明令禁止），只能在移动侧
/// 复写同一字面量。改名时两处必须一起改。
const String kMobileStartupLogName = 'actlog_startup.log';

/// 移动壳首屏（有 `ProviderScope` 时才挂这个）。
class MobileShellHome extends ConsumerStatefulWidget {
  /// 构造。
  const MobileShellHome({super.key, this.dataDirPath, this.onProbe});

  /// 数据目录（写启动日志用；`null` 则只打印不落盘）。
  final String? dataDirPath;

  /// 探针回调（测试注入用；生产为 `null`，走 `debugPrint` + 启动日志）。
  final void Function(String line)? onProbe;

  @override
  ConsumerState<MobileShellHome> createState() => _MobileShellHomeState();
}

class _MobileShellHomeState extends ConsumerState<MobileShellHome> {
  int _index = 0;
  bool _probeSent = false;

  @override
  void initState() {
    super.initState();
    // 首帧构建完成之后再探针：此时 Scaffold / tab 树已经真实挂上，
    // `db=ok` 才是「界面起来了并且能读库」的意思。
    WidgetsBinding.instance.addPostFrameCallback((_) => _emitProbe());
  }

  Future<void> _emitProbe() async {
    if (_probeSent || !mounted) return;
    _probeSent = true;
    final ActLogRepositories repos = ref.read(repositoriesProvider);
    final String date = ref.read(todayProvider);
    final String line = await probeMobileReadyLine(
      screens: kMobileTabIds.length,
      tabs: kMobileTabIds,
      dbCheck: () async {
        await repos.planItem.listByDate(date);
      },
    );
    if (!mounted) return;

    final void Function(String)? onProbe = widget.onProbe;
    if (onProbe != null) {
      // 测试通道：只回调，不写盘（widget 测试的假时钟下真实 IO 会挂住）。
      onProbe(line);
      return;
    }

    debugPrint(line);
    final String? dir = widget.dataDirPath;
    if (dir == null) return;
    try {
      await File(p.join(dir, kMobileStartupLogName)).writeAsString(
        '${DateTime.now().toIso8601String()} $line\n',
        mode: FileMode.append,
        flush: true,
      );
    } on Object catch (error) {
      // 日志写不进去不能影响界面；单独一行错误，不污染契约行。
      debugPrint('b58.mobile.ready.log=err $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.appName)),
      body: SafeArea(
        top: false,
        child: IndexedStack(
          index: _index,
          children: const <Widget>[
            _TodayTab(),
            _RecordsTab(),
            _CaptureTab(),
          ],
        ),
      ),
      bottomNavigationBar: _MobileBottomBar(
        index: _index,
        onSelect: (int next) => setState(() => _index = next),
      ),
    );
  }
}

// =============================================================================
// 兜底界面：没有 ProviderScope（widget 测试直接 pump 根组件）时用
// =============================================================================
// 生产链路永远有 `ProviderScope`（`main.dart` 的 startMobile 分支），这个界面
// 只在「有人单独 pump MobileShellApp」时出现。它必须**不碰任何 provider**，
// 否则整棵树崩在容器查找上；同时保留应用名与数据目录，B57 的断言继续成立。
// =============================================================================

/// 无数据容器的降级首屏。
class MobileShellOffline extends StatelessWidget {
  /// 构造。
  const MobileShellOffline({super.key, this.dataDirPath});

  /// 数据目录绝对路径（可见即可）。
  final String? dataDirPath;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.appName)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            Text(t.appName, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(t.mobileOfflineNotice, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
            _OfflineTabRow(icon: Icons.today_outlined, label: t.mobileNavToday),
            _OfflineTabRow(
              icon: Icons.list_alt_outlined,
              label: t.mobileNavRecords,
            ),
            _OfflineTabRow(
              icon: Icons.add_circle_outline,
              label: t.mobileNavCapture,
            ),
            if (dataDirPath != null) ...<Widget>[
              const SizedBox(height: 24),
              Text(t.mobileDataDirLabel, style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              SelectableText(dataDirPath!, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _OfflineTabRow extends StatelessWidget {
  const _OfflineTabRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: theme.colorScheme.outline),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
  }
}

// =============================================================================
// 底部导航
// =============================================================================

class _TabSpec {
  const _TabSpec(this.id, this.icon, this.activeIcon, this.label);

  final String id;
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class _MobileBottomBar extends StatelessWidget {
  const _MobileBottomBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final List<_TabSpec> tabs = <_TabSpec>[
      _TabSpec('today', Icons.today_outlined, Icons.today, t.mobileNavToday),
      _TabSpec(
        'records',
        Icons.list_alt_outlined,
        Icons.list_alt,
        t.mobileNavRecords,
      ),
      _TabSpec(
        'capture',
        Icons.add_circle_outline,
        Icons.add_circle,
        t.mobileNavCapture,
      ),
    ];
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: SafeArea(
        top: false,
        child: Row(
          children: <Widget>[
            for (int i = 0; i < tabs.length; i++)
              Expanded(
                child: InkWell(
                  key: ValueKey<String>('mobile-tab-${tabs[i].id}'),
                  onTap: () => onSelect(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          i == index ? tabs[i].activeIcon : tabs[i].icon,
                          size: 22,
                          color: i == index
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tabs[i].label,
                            maxLines: 1,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: i == index
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// tab 1 · 今日概览
// =============================================================================

class _TodayTab extends ConsumerWidget {
  const _TodayTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final String date = ref.watch(todayProvider);
    final AsyncValue<List<PlanItemData>> entriesAsync =
        ref.watch(mobileTodayEntriesProvider);
    final AsyncValue<List<HabitData>> habitsAsync =
        ref.watch(mobileHabitsProvider);
    final AsyncValue<List<HabitCheckinData>> checkinsAsync =
        ref.watch(mobileCheckinsProvider);

    final List<PlanItemData> entries = <PlanItemData>[
      ...?entriesAsync.asData?.value,
    ]..sort((PlanItemData a, PlanItemData b) => b.createdAt.compareTo(a.createdAt));
    final List<HabitData> habits = <HabitData>[...?habitsAsync.asData?.value];
    final Set<String> checked = <String>{
      for (final HabitCheckinData row
          in checkinsAsync.asData?.value ?? const <HabitCheckinData>[])
        if (row.status == 'done') row.habitId,
    };
    final int doneCount =
        entries.where((PlanItemData e) => e.status == 'done').length;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(mobileTodayEntriesProvider);
        ref.invalidate(mobileHabitsProvider);
        ref.invalidate(mobileCheckinsProvider);
        try {
          await ref.read(mobileTodayEntriesProvider.future);
        } on Object {
          // 失败由下面的 error 分支展示，下拉动作本身不抛。
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          Text(t.mobileTodayTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: 2),
          Text('$date · ${t.mobilePullToRefresh}',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _StatChip(label: t.mobileStatEntries, value: '${entries.length}'),
              _StatChip(label: t.mobileStatDone, value: '$doneCount'),
              _StatChip(
                label: t.mobileStatHabits,
                value: t.mobileHabitCount(checked.length, habits.length),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(t.mobileRecentTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          if (entriesAsync.isLoading && entries.isEmpty)
            Text(t.mobileLoading)
          else if (entriesAsync.hasError)
            Text(
              t.mobileLoadFailed('${entriesAsync.error}'),
              style: TextStyle(color: theme.colorScheme.error),
            )
          else if (entries.isEmpty)
            Text(t.mobileTodayEmpty, style: theme.textTheme.bodyMedium)
          else
            for (final PlanItemData entry in entries.take(3))
              _EntryRow(entry: entry),
          const SizedBox(height: 24),
          Text(t.mobileHabitTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          if (habitsAsync.isLoading && habits.isEmpty)
            Text(t.mobileLoading)
          else if (habitsAsync.hasError)
            Text(
              t.mobileLoadFailed('${habitsAsync.error}'),
              style: TextStyle(color: theme.colorScheme.error),
            )
          else if (habits.isEmpty)
            Text(t.mobileHabitEmpty, style: theme.textTheme.bodyMedium)
          else
            for (final HabitData habit in habits)
              _HabitRow(
                habit: habit,
                checked: checked.contains(habit.id),
                onChanged: (bool value) =>
                    _toggleHabitCheckin(context, ref, habit, value),
              ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(value, style: theme.textTheme.titleMedium),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({
    required this.habit,
    required this.checked,
    required this.onChanged,
  });

  final HabitData habit;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Checkbox(
          key: ValueKey<String>('mobile-habit-${habit.id}'),
          value: checked,
          onChanged: (bool? value) => onChanged(value ?? false),
        ),
        Expanded(
          child: Text(
            habit.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}

/// 勾选 / 取消勾选一次习惯打卡（真写库）。
///
/// 取消勾选写成 `CheckinStatus.skip`（合法中断出口）而不是删行：`core_data`
/// 对外只暴露 `upsertCheckin`，`skip` 的语义是「今天不做、不断连击」，
/// 与「取消勾选」最接近；统计口径只把 `done` 算作已打卡。
Future<void> _toggleHabitCheckin(
  BuildContext context,
  WidgetRef ref,
  HabitData habit,
  bool checked,
) async {
  final AppLocalizations t = L10nScope.of(context);
  final String date = ref.read(todayProvider);
  try {
    await ref.read(repositoriesProvider).habit.upsertCheckin(
          habitId: habit.id,
          date: date,
          status: checked ? CheckinStatus.done : CheckinStatus.skip,
          value: checked ? 1 : 0,
        );
    ref.invalidate(mobileCheckinsProvider);
  } on Object catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t.mobileCheckinFailed('$error'))),
    );
  }
}

// =============================================================================
// tab 2 · 记录
// =============================================================================

class _RecordsTab extends ConsumerWidget {
  const _RecordsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<PlanItemData>> async =
        ref.watch(mobileRecentEntriesProvider);
    final List<PlanItemData> rows = <PlanItemData>[
      ...?async.asData?.value,
    ]..sort((PlanItemData a, PlanItemData b) {
        final int byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
      });

    final List<Widget> children = <Widget>[
      Text(t.mobileRecordsTitle, style: theme.textTheme.titleLarge),
      const SizedBox(height: 2),
      Text(t.mobileRecordsSubtitle, style: theme.textTheme.bodySmall),
      const SizedBox(height: 12),
    ];
    if (async.isLoading && rows.isEmpty) {
      children.add(Text(t.mobileLoading));
    } else if (async.hasError) {
      children.add(
        Text(
          t.mobileLoadFailed('${async.error}'),
          style: TextStyle(color: theme.colorScheme.error),
        ),
      );
    } else if (rows.isEmpty) {
      children.add(Text(t.mobileRecordsEmpty, style: theme.textTheme.bodyMedium));
    } else {
      String? lastDate;
      for (final PlanItemData row in rows) {
        if (row.date != lastDate) {
          lastDate = row.date;
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(row.date, style: theme.textTheme.titleSmall),
            ),
          );
        }
        children.add(_EntryRow(entry: row));
      }
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(mobileRecentEntriesProvider);
        ref.invalidate(mobileTodayEntriesProvider);
        try {
          await ref.read(mobileRecentEntriesProvider.future);
        } on Object {
          // 失败由 error 分支展示，下拉动作本身不抛。
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: children,
      ),
    );
  }
}

// =============================================================================
// tab 3 · 快速记一条
// =============================================================================

class _CaptureTab extends ConsumerStatefulWidget {
  const _CaptureTab();

  @override
  ConsumerState<_CaptureTab> createState() => _CaptureTabState();
}

class _CaptureTabState extends ConsumerState<_CaptureTab> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _detail = TextEditingController();
  bool _saving = false;
  String? _error;
  PlanItemData? _readBack;

  @override
  void dispose() {
    _title.dispose();
    _detail.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final AppLocalizations t = L10nScope.of(context);
    final String title = _title.text.trim();
    final String detail = _detail.text.trim();
    if (title.isEmpty) {
      setState(() => _error = t.mobileCaptureEmptyTitle);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final String date = ref.read(todayProvider);
      final PlanItemRepository repo = ref.read(repositoriesProvider).planItem;
      final String id = await repo.create(
        date: date,
        title: title,
        detail: detail,
      );
      // 写完立刻按同一日期读回来 —— 「写进去了」+「读得出来」才算能记。
      final List<PlanItemData> rows = await repo.listByDate(date);
      PlanItemData? row;
      for (final PlanItemData candidate in rows) {
        if (candidate.id == id) {
          row = candidate;
          break;
        }
      }
      if (row == null) {
        throw StateError('created id=$id not found after read-back');
      }
      ref.invalidate(mobileTodayEntriesProvider);
      ref.invalidate(mobileRecentEntriesProvider);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _readBack = row;
        _title.clear();
        _detail.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.mobileCaptureSaved)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = t.mobileCaptureFailed('$error');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final PlanItemData? readBack = _readBack;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        Text(t.mobileCaptureTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: 2),
        Text(t.mobileCaptureSubtitle, style: theme.textTheme.bodySmall),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey<String>('mobile-capture-title'),
          controller: _title,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: t.mobileCaptureHint,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey<String>('mobile-capture-detail'),
          controller: _detail,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: t.mobileCaptureDetailHint,
            border: const OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey<String>('mobile-capture-save'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? t.mobileCaptureSaving : t.mobileCaptureSave),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
        if (readBack != null) ...<Widget>[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.mobileCaptureReadBack(readBack.title),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${readBack.date} · ${t.mobileStatusLabel(readBack.status)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// 条目行（两个 tab 共用）
// =============================================================================

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final PlanItemData entry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final bool done = entry.status == 'done';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              done ? Icons.check_circle_outline : Icons.radio_button_unchecked,
              size: 18,
              color: done ? theme.colorScheme.primary : theme.colorScheme.outline,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  <String>[
                    entry.date,
                    t.mobileStatusLabel(entry.status),
                    if (entry.detail.isNotEmpty) entry.detail,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}