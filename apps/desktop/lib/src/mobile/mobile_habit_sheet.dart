// =============================================================================
// 习惯管理弹层（B61 T1）
// =============================================================================
// 入口在今日页「今日习惯」小节标题行右侧。弹层是**单层**的：列表与表单在同一个
// 路由里用 `setState` 切换，不叠第二层 bottom sheet —— 叠层会让返回键语义变
// 含糊（关表单还是关整个管理界面），也让测试分不清当前在哪一层。
//
// 列表口径是 `listActive()`（未归档 = 可管理），**不是**今日排程：起算日在未来、
// 或只排在某几个星期几的习惯今天不排程，但它照样得能改、能归档。
//
// 两道界面校验在写库之前完成（仓储层也会拒，但界面的行内提示才是用户看得到的）：
//  * 名称空白 ⇒ [AppLocalizations.mobileHabitNameEmpty]；
//  * 频率只给单位不给次数 ⇒ [AppLocalizations.mobileHabitFrequencyIncomplete]。
// 校验失败时一个字节都不写。
// =============================================================================

import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../providers.dart';
import 'mobile_data.dart';
import 'mobile_strings.dart';

/// 习惯管理弹层：未归档习惯的列表 + 新增 / 编辑 / 归档。
class MobileHabitManagerSheet extends ConsumerStatefulWidget {
  /// 构造。
  const MobileHabitManagerSheet({super.key});

  @override
  ConsumerState<MobileHabitManagerSheet> createState() =>
      _HabitManagerSheetState();
}

class _HabitManagerSheetState extends ConsumerState<MobileHabitManagerSheet> {
  /// 正在编辑的习惯；与 [_creating] 同时为 `false` 时显示列表。
  HabitData? _editing;

  /// 是否在「新增」表单。
  bool _creating = false;

  bool get _formOpen => _creating || _editing != null;

  void _startCreate() {
    setState(() {
      _creating = true;
      _editing = null;
    });
  }

  void _startEdit(HabitData habit) {
    setState(() {
      _creating = false;
      _editing = habit;
    });
  }

  void _backToList() {
    setState(() {
      _creating = false;
      _editing = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    return Padding(
      key: const ValueKey<String>('mobile-habit-sheet'),
      // 键盘顶起来时把弹层整体抬高，避免输入框被输入法盖住。
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(t.mobileHabitManagerTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            if (_formOpen)
              _HabitForm(
                // key 随「新建 / 编辑哪一条」切换：换一条习惯必须是全新的表单状态，
                // 不能把上一条的输入带过去。
                key: ValueKey<String>(_editing?.id ?? 'mobile-habit-form-new'),
                habit: _editing,
                onDone: _backToList,
              )
            else
              ..._buildList(context, t, theme),
          ],
        ),
      ),
    );
  }

  /// 列表态：口径 = 未归档习惯（[mobileActiveHabitsProvider]）。
  List<Widget> _buildList(
    BuildContext context,
    AppLocalizations t,
    ThemeData theme,
  ) {
    final AsyncValue<List<HabitData>> async =
        ref.watch(mobileActiveHabitsProvider);
    final List<HabitData> habits = <HabitData>[...?async.asData?.value];
    return <Widget>[
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton(
          key: const ValueKey<String>('mobile-habit-new'),
          onPressed: _startCreate,
          child: Text(t.mobileHabitNew),
        ),
      ),
      const SizedBox(height: 8),
      if (async.isLoading && habits.isEmpty)
        Text(t.mobileLoading)
      else if (async.hasError)
        Text(
          t.mobileLoadFailed('${async.error}'),
          style: TextStyle(color: theme.colorScheme.error),
        )
      else if (habits.isEmpty)
        Text(t.mobileHabitManagerEmpty, style: theme.textTheme.bodyMedium)
      else
        for (final HabitData habit in habits)
          _HabitListRow(habit: habit, onEdit: () => _startEdit(habit)),
    ];
  }
}

/// 管理列表的一行：名称 / 频率摘要 + 「编辑」。
class _HabitListRow extends StatelessWidget {
  const _HabitListRow({required this.habit, required this.onEdit});

  final HabitData habit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final String frequency = _frequencyText(t, habit);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  habit.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge,
                ),
                if (frequency.isNotEmpty)
                  Text(frequency, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          TextButton(
            key: ValueKey<String>('mobile-habit-edit-${habit.id}'),
            onPressed: onEdit,
            child: Text(t.mobileHabitEdit),
          ),
        ],
      ),
    );
  }
}

/// 频率摘要（「每周 3」这种）。未启用频率时返回空串。
String _frequencyText(AppLocalizations t, HabitData habit) {
  final HabitFrequencyUnit? unit = HabitFrequencyUnit.fromCode(
    habit.frequencyUnit,
  );
  final int? times = habit.frequencyTimes;
  if (unit == null || times == null) return '';
  final String unitLabel = switch (unit) {
    HabitFrequencyUnit.day => t.mobileHabitUnitDay,
    HabitFrequencyUnit.week => t.mobileHabitUnitWeek,
    HabitFrequencyUnit.month => t.mobileHabitUnitMonth,
  };
  return '$unitLabel $times';
}

/// 新增 / 编辑表单。`habit == null` 即新增。
class _HabitForm extends ConsumerStatefulWidget {
  const _HabitForm({super.key, this.habit, required this.onDone});

  /// 要编辑的习惯；`null` = 新增。
  final HabitData? habit;

  /// 保存成功 / 点「返回列表」后回到列表态。
  final VoidCallback onDone;

  @override
  ConsumerState<_HabitForm> createState() => _HabitFormState();
}

class _HabitFormState extends ConsumerState<_HabitForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.habit?.name ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.habit?.description ?? '',
  );
  late final TextEditingController _times = TextEditingController(
    text: widget.habit?.frequencyTimes?.toString() ?? '',
  );
  late HabitFrequencyUnit? _unit = HabitFrequencyUnit.fromCode(
    widget.habit?.frequencyUnit,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _times.dispose();
    super.dispose();
  }

  String _unitLabel(AppLocalizations t, HabitFrequencyUnit unit) =>
      switch (unit) {
        HabitFrequencyUnit.day => t.mobileHabitUnitDay,
        HabitFrequencyUnit.week => t.mobileHabitUnitWeek,
        HabitFrequencyUnit.month => t.mobileHabitUnitMonth,
      };

  Future<void> _save() async {
    final AppLocalizations t = L10nScope.of(context);
    final String name = _name.text.trim();
    final String description = _description.text.trim();
    final String timesRaw = _times.text.trim();
    final HabitFrequencyUnit? unit = _unit;
    if (name.isEmpty) {
      setState(() => _error = t.mobileHabitNameEmpty);
      return;
    }
    if (unit == null && timesRaw.isNotEmpty) {
      // 次数有值但没选单位：仓储的成对校验会拒，界面先挡。
      setState(() => _error = t.mobileHabitUnitRequired);
      return;
    }
    int? times;
    if (unit != null) {
      if (timesRaw.isEmpty) {
        setState(() => _error = t.mobileHabitFrequencyIncomplete);
        return;
      }
      final int? parsed = int.tryParse(timesRaw);
      final int max = unit.maxTimes;
      if (parsed == null || parsed < 1 || parsed > max) {
        setState(() => _error = t.mobileHabitTimesInvalid(max));
        return;
      }
      times = parsed;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final HabitData? existing = widget.habit;
      if (existing == null) {
        await ref.read(repositoriesProvider).habit.createHabit(
              name: name,
              description: description,
              frequencyUnit: unit,
              frequencyTimes: times,
            );
      } else {
        // `null` 在 updateHabit 里的语义是「不改」，清空频率要用显式开关。
        final bool clearFrequency = unit == null &&
            HabitFrequencyUnit.fromCode(existing.frequencyUnit) != null;
        await ref.read(repositoriesProvider).habit.updateHabit(
              id: existing.id,
              name: name,
              description: description,
              frequencyUnit: unit,
              frequencyTimes: times,
              clearFrequency: clearFrequency,
            );
      }
      ref.invalidate(mobileActiveHabitsProvider);
      ref.invalidate(mobileHabitsProvider);
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(content: Text(t.mobileHabitSaved(name))),
      );
      widget.onDone();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = t.mobileHabitSaveFailed('$error');
      });
    }
  }

  Future<void> _archive() async {
    final AppLocalizations t = L10nScope.of(context);
    final HabitData? existing = widget.habit;
    if (existing == null) return;
    // 归档是一次明确的点击动作：不弹二次确认（历史打卡保留，可恢复）。
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(repositoriesProvider).habit.archive(existing.id);
      ref.invalidate(mobileActiveHabitsProvider);
      ref.invalidate(mobileHabitsProvider);
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text(t.mobileHabitArchived(existing.name))),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = t.mobileHabitArchiveFailed('$error');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('mobile-habit-name'),
          controller: _name,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: t.mobileHabitNameLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey<String>('mobile-habit-description'),
          controller: _description,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: t.mobileHabitDescriptionLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        Text(t.mobileHabitFrequencyLabel, style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            for (final HabitFrequencyUnit unit in HabitFrequencyUnit.values)
              FilterChip(
                key: ValueKey<String>('mobile-habit-freq-${unit.code}'),
                label: Text(_unitLabel(t, unit)),
                selected: _unit == unit,
                // 再点一次取消选中：清空频率（含次数）需要这个出口。
                onSelected: (bool selected) =>
                    setState(() => _unit = selected ? unit : null),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey<String>('mobile-habit-times'),
          controller: _times,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: t.mobileHabitTimesLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            FilledButton(
              key: const ValueKey<String>('mobile-habit-save'),
              onPressed: _busy ? null : _save,
              child: Text(t.mobileHabitSave),
            ),
            if (widget.habit != null)
              TextButton(
                key: const ValueKey<String>('mobile-habit-archive'),
                onPressed: _busy ? null : _archive,
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: Text(t.mobileHabitArchive),
              ),
            TextButton(
              key: const ValueKey<String>('mobile-habit-back'),
              onPressed: _busy ? null : widget.onDone,
              child: Text(t.mobileHabitBack),
            ),
          ],
        ),
      ],
    );
  }
}