// =============================================================================
// tab 1 · 今日概览（B60 W1 从 mobile_home.dart 拆出）
// =============================================================================
// 今日条目数 / 最近条目 / 习惯打卡（可勾选）。数据全部来自 `core_data` 仓储，
// 与桌面端同一份口径（`todayProvider`）。
// =============================================================================

import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../providers.dart';
import 'mobile_data.dart';
import 'mobile_home.dart';
import 'mobile_strings.dart';

/// 今日概览页（tab 1）。
class MobileTodayTab extends ConsumerWidget {
  /// 构造。
  const MobileTodayTab({super.key});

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
              MobileEntryRow(entry: entry),
          const SizedBox(height: 24),
          // 小节标题右侧挂「管理习惯」入口（B61 T1）：管理口径是
          // `listActive()`，与今日是否排程无关。
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  t.mobileHabitTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton(
                key: const ValueKey<String>('mobile-habit-manage'),
                onPressed: () => _openHabitManager(context),
                child: Text(t.mobileHabitManage),
              ),
            ],
          ),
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

/// 打开习惯管理弹层（B61 T1）。列表口径是 `listActive()`（未归档）而不是
/// 今日排程：起算日在未来、或只排某几个星期几的习惯照样能改、能归档。
Future<void> _openHabitManager(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) => const MobileHabitManagerSheet(),
  );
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