// =============================================================================
// 移动端循环任务弹层（B63 W2 · B）
// =============================================================================
// 新建一条循环规则：标题 / 备注 / 起始时刻 / 时长 / 重复星期。
//
// 两条与桌面 `recurring_task_dialog.dart` 对齐的口径（**不是**新发明）：
//   1. 默认掩码 = 工作日 ∪ 创建日星期：否则「周六建一条工作日规则」今天
//      什么都排不出来，用户会以为没保存成功；
//   2. 起始时刻 < 06:00 时夹到 06:00：桌面时间轴从 06:00 起算，早于它的
//      条目在网格上无处安放。夹值前先告知，不静默改数据。
//
// 写库只走 `repos.recurring.create` + `materializeDate(today)`，不直接执行
// `db.execute`。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../providers.dart';
import 'mobile_data.dart';
import 'mobile_strings.dart';

/// 桌面时间轴的最早可排时刻（06:00）。
///
/// 与 `apps/desktop/lib/src/widgets/recurring_task_dialog.dart` 的
/// `_timelineFirstMinute` 同一个值；移动侧不 import 桌面 widget 层，
/// 所以在这里复写一份，改值时两处一起改。
const int _kTimelineFirstMinute = 6 * 60;

/// 打开「新建循环规则」弹层。
Future<void> showMobileRecurringCreateSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext context) => const MobileRecurringCreateSheet(),
  );
}

/// 「新建循环规则」弹层。
class MobileRecurringCreateSheet extends ConsumerStatefulWidget {
  /// 构造。
  const MobileRecurringCreateSheet({super.key});

  @override
  ConsumerState<MobileRecurringCreateSheet> createState() =>
      _MobileRecurringCreateSheetState();
}

class _MobileRecurringCreateSheetState
    extends ConsumerState<MobileRecurringCreateSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final TextEditingController _startCtrl = TextEditingController(text: '09:00');
  final TextEditingController _durationCtrl =
      TextEditingController(text: '30');

  late final int _todayIsoWeekday;
  late int _mask;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _todayIsoWeekday = DateTime.parse(ref.read(todayProvider)).weekday;
    _mask = WeekdayMask.workdays | WeekdayMask.bitOf(_todayIsoWeekday);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    _startCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final AppLocalizations t = L10nScope.of(context);
    final String title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = t.mobileRecurringTitleRequired);
      return;
    }
    final int? parsedStart = parseMinuteOfDay(_startCtrl.text.trim());
    if (parsedStart == null) {
      setState(() => _error = t.mobileRecurringStartInvalid);
      return;
    }
    final int? duration = int.tryParse(_durationCtrl.text.trim());
    if (duration == null || duration <= 0 || duration > minutesPerDay) {
      setState(() => _error = t.mobileRecurringDurationInvalid);
      return;
    }
    if (_mask == WeekdayMask.none) {
      setState(() => _error = t.mobileRecurringWeekdaysRequired);
      return;
    }

    int mask = _mask;
    final List<String> notes = <String>[];
    if (!WeekdayMask.includes(mask, _todayIsoWeekday)) {
      mask |= WeekdayMask.bitOf(_todayIsoWeekday);
      notes.add(
        t.mobileRecurringMergedWeekday(
          t.mobileWeekdayName(_todayIsoWeekday),
        ),
      );
    }
    int startMinute = parsedStart;
    if (startMinute < _kTimelineFirstMinute) {
      startMinute = _kTimelineFirstMinute;
      notes.add(
        t.mobileRecurringTimeClamped(
          formatMinuteOfDay(_kTimelineFirstMinute),
        ),
      );
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final RecurringTaskRepository repo =
          ref.read(repositoriesProvider).recurring;
      final String id = await repo.create(
        title: title,
        weekdayMask: mask,
        startMinute: startMinute,
        durationMinutes: duration,
        note: _noteCtrl.text.trim(),
      );
      final String today = ref.read(todayProvider);
      await repo.materializeDate(today);
      ref.invalidate(mobileRecurringRulesProvider);
      ref.invalidate(mobileTodayEntriesProvider);
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      final String message = <String>[
        t.mobileRecurringCreated,
        ...notes,
      ].join(' · ');
      messenger.showSnackBar(SnackBar(content: Text(message)));
      // `id` 只在需要时有用；这里保留给调试日志之外的未来扩展会变成未用变量，
      // 所以显式消费一次（规则 id 由 Stream 列表回读，不在界面持有）。
      assert(id.isNotEmpty, 'recurring.create 必须返回规则 id');
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = t.mobileRecurringSaveFailed('$error');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    return Padding(
      key: const ValueKey<String>('mobile-recurring-create-sheet'),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              t.mobileRecurringCreateTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('mobile-recurring-title'),
              controller: _titleCtrl,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: t.mobileRecurringFieldTitle,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey<String>('mobile-recurring-note'),
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: t.mobileRecurringFieldNote,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey<String>('mobile-recurring-start'),
              controller: _startCtrl,
              decoration: InputDecoration(
                labelText: t.mobileRecurringFieldStart,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey<String>('mobile-recurring-duration'),
              controller: _durationCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: t.mobileRecurringFieldDuration,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t.mobileRecurringFieldWeekdays,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (int weekday = 1; weekday <= 7; weekday++)
                  FilterChip(
                    key: ValueKey<String>(
                      'mobile-recurring-weekday-$weekday',
                    ),
                    label: Text(t.mobileWeekdayShort(weekday)),
                    selected: WeekdayMask.includes(_mask, weekday),
                    onSelected: (bool selected) {
                      setState(() {
                        final int bit = WeekdayMask.bitOf(weekday);
                        _mask = selected ? (_mask | bit) : (_mask & ~bit);
                      });
                    },
                  ),
              ],
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey<String>('mobile-recurring-save'),
              onPressed: _busy ? null : _save,
              child: Text(t.mobileRecurringSave),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey<String>('mobile-recurring-cancel'),
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: Text(t.mobileRecurringCancel),
            ),
          ],
        ),
      ),
    );
  }
}