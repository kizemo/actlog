// =============================================================================
// 条目详情弹层（B60 W1 从 mobile_home.dart 拆出）
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../providers.dart';
import 'mobile_data.dart';
import 'mobile_strings.dart';

/// 条目详情弹层：编辑标题 / 备注、标记完成 / 已取消、二次确认后软删除。
///
/// 每次操作都走仓储真写库，成功后同时刷新记录页与今日概览；失败一律
/// 内联提示 + `SnackBar`，不吞异常（与今日页的习惯打卡同一写法）。
class MobileEntryDetailSheet extends ConsumerStatefulWidget {
  /// 构造。
  const MobileEntryDetailSheet({super.key, required this.entry});

  /// 要编辑的条目（软删除 / 改状态都只认它的 `id`）。
  final PlanItemData entry;

  @override
  ConsumerState<MobileEntryDetailSheet> createState() =>
      _EntryDetailSheetState();
}

class _EntryDetailSheetState extends ConsumerState<MobileEntryDetailSheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.entry.title);
  late final TextEditingController _detail =
      TextEditingController(text: widget.entry.detail);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _detail.dispose();
    super.dispose();
  }

  /// 一次改动同时影响两个列表：记录页（30 天）与今日概览（当天）。
  void _refreshLists() {
    ref.invalidate(mobileHistoryEntriesProvider);
    ref.invalidate(mobileTodayEntriesProvider);
  }

  Future<void> _save() async {
    final AppLocalizations t = L10nScope.of(context);
    final String title = _title.text.trim();
    final String detail = _detail.text.trim();
    if (title.isEmpty) {
      // 仓储层的 `setTitle` 明确不校验空串（空串是界面决策）；标题为空
      // 会变成列表里一条没有内容的行，所以必须在写库前挡住。
      setState(() => _error = t.mobileCaptureEmptyTitle);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final PlanItemRepository repo = ref.read(repositoriesProvider).planItem;
    try {
      await repo.setTitle(widget.entry.id, title);
      await repo.setDetail(widget.entry.id, detail);
      _refreshLists();
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text(t.mobileCaptureSaved)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = t.mobileEntrySaveFailed('$error');
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.mobileEntrySaveFailed('$error'))),
      );
    }
  }

  Future<void> _setStatus(PlanStatus status) async {
    final AppLocalizations t = L10nScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(repositoriesProvider)
          .planItem
          .setStatus(widget.entry.id, status);
      _refreshLists();
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            t.mobileEntryMarked(t.mobileStatusLabel(status.code)),
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = t.mobileEntryStatusFailed('$error');
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.mobileEntryStatusFailed('$error'))),
      );
    }
  }

  Future<void> _confirmDelete() async {
    final AppLocalizations t = L10nScope.of(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(t.mobileEntryDeleteTitle),
        content: Text(t.mobileEntryDeleteBody),
        actions: <Widget>[
          TextButton(
            key: const ValueKey<String>('mobile-entry-delete-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.mobileEntryCancel),
          ),
          FilledButton(
            key: const ValueKey<String>('mobile-entry-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.mobileEntryDelete),
          ),
        ],
      ),
    );
    // 取消 / 点外部关闭都返回 null：一个字节都不写。
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(repositoriesProvider).planItem.softDelete(widget.entry.id);
      _refreshLists();
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text(t.mobileEntryDeleted)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = t.mobileEntryDeleteFailed('$error');
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.mobileEntryDeleteFailed('$error'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    return Padding(
      key: const ValueKey<String>('mobile-entry-sheet'),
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
            Text(t.mobileEntrySheetTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${widget.entry.date} · '
              '${t.mobileStatusLabel(widget.entry.status)}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey<String>('mobile-entry-title'),
              controller: _title,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: t.mobileEntryTitleLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('mobile-entry-detail'),
              controller: _detail,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: t.mobileEntryDetailLabel,
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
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
                  key: const ValueKey<String>('mobile-entry-save'),
                  onPressed: _busy ? null : _save,
                  child: Text(t.mobileEntrySave),
                ),
                OutlinedButton(
                  key: const ValueKey<String>('mobile-entry-mark-done'),
                  onPressed: _busy ? null : () => _setStatus(PlanStatus.done),
                  child: Text(t.mobileEntryMarkDone),
                ),
                OutlinedButton(
                  key: const ValueKey<String>('mobile-entry-mark-dropped'),
                  onPressed:
                      _busy ? null : () => _setStatus(PlanStatus.cancelled),
                  child: Text(t.mobileEntryMarkDropped),
                ),
                TextButton(
                  key: const ValueKey<String>('mobile-entry-delete'),
                  onPressed: _busy ? null : _confirmDelete,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  child: Text(t.mobileEntryDelete),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}