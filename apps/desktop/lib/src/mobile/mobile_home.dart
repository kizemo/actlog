// =============================================================================
// 移动端首屏（B58 W1）· 壳与共用组件（B60 W1 拆分）
// =============================================================================
// 原 1,127 行单文件按职责拆成八份（B60 W1 拆五个，B63 W2 扩到 5 tab 再拆两个，
// B63 W3 换掉第 2 / 3 位：记录页与快速记一条退出底栏，文件保留不删）：
//   * mobile_home.dart  —— 本文件：壳 / 兜底页 / 底栏 / 共用行组件
//   * mobile_today_tab.dart / mobile_habits_tab.dart / mobile_learning_tab.dart
//     / mobile_todo_tab.dart / mobile_more_tab.dart —— 五个 tab，顺序即底栏顺序
//   * mobile_brand_head.dart —— 手机端 AppBar 品牌头（图标 + 知行日志 / FluxLog）
//   * mobile_records_tab.dart / mobile_capture_tab.dart —— 记录、快速记一条（不在底栏）
//   * mobile_entry_detail_sheet.dart —— 条目详情弹层
//
// 本文件继续 `export` 拆出去的文件：`package:fluxlog/src/mobile/mobile_home.dart`
// 这条 import 路径仍然能拿到全部公开符号，既有测试（b58 / b59）一行不用改。
//
// tab 顺序必须与 `kMobileTabIds`、`IndexedStack` children、底栏 `tabs` 完全一致，
// 否则 `mobile-tab-<id>` 点到的位置和实际渲染的页会错位。
//
// 三条纪律：不 import `window_manager` / `tray_manager` / `desktop_shell.dart`；
// 数据一律从 `core_data` 仓储读，没有硬编码假数据；任何一排都**不写死高度**
// （底栏 Row + 内在高度，正文 ListView），200% 字号下也不出 `RenderFlex overflowed`。
// 首屏真正构建完成后打印一次 `b58.mobile.ready=...`（设备门禁的判据）。
// =============================================================================

import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../providers.dart';
import 'mobile_brand_head.dart';
import 'mobile_data.dart';
import 'mobile_habit_sheet.dart';
import 'mobile_habits_tab.dart';
import 'mobile_learning_tab.dart';
import 'mobile_more_tab.dart';
import 'mobile_strings.dart';
import 'mobile_today_tab.dart';
import 'mobile_todo_tab.dart';

export 'mobile_capture_tab.dart';
export 'mobile_entry_detail_sheet.dart';
export 'mobile_habit_sheet.dart';
export 'mobile_habits_tab.dart';
export 'mobile_learning_tab.dart';
export 'mobile_more_tab.dart';
export 'mobile_records_range_sheet.dart';
export 'mobile_records_tab.dart';
export 'mobile_recurring_sheet.dart';
export 'mobile_recurring_tab.dart';
export 'mobile_today_tab.dart';
export 'mobile_todo_sheet.dart';
export 'mobile_todo_tab.dart';

/// 移动端启动日志文件名。
///
/// 与 `desktop_shell.dart` 的 `kStartupLogName` 必须同名：设备取证只看
/// `<数据目录>/fluxlog_startup.log` 这一个文件。这里不能直接 import 那个常量
/// —— 那个文件 import 了桌面插件（派工书 §2.4 明令禁止），只能在移动侧
/// 复写同一字面量。改名时两处必须一起改。
const String kMobileStartupLogName = 'fluxlog_startup.log';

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
    final FluxLogRepositories repos = ref.read(repositoriesProvider);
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
    return Scaffold(
      appBar: AppBar(title: const MobileBrandHead()),
      body: SafeArea(
        top: false,
        child: IndexedStack(
          index: _index,
          children: const <Widget>[
            MobileTodayTab(),
            MobileHabitsTab(),
            MobileLearningTab(),
            MobileTodoTab(),
            MobileMoreTab(),
          ],
        ),
      ),
      bottomNavigationBar: _MobileBottomBar(
        index: _index,
        onSelect: (int next) => setState(() => _index = next),
      ),
      // B63 W4b 诉求 1：习惯页底栏上方的 + 按钮（实现见 mobile_habit_sheet.dart）。
      floatingActionButton: mobileHabitsFab(context, _index),
    );
  }
}

// =============================================================================
// 兜底界面：没有 ProviderScope（widget 测试直接 pump 根组件）时用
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
      appBar: AppBar(title: const MobileBrandHead()),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            Text(t.appName, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(t.mobileOfflineNotice, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
            ..._offlineRows(t),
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

/// 兜底页的五行 tab 说明（顺序必须与 [kMobileTabIds] 一致）。
List<Widget> _offlineRows(AppLocalizations t) => <Widget>[
  _OfflineTabRow(icon: Icons.today_outlined, label: t.mobileNavToday),
  _OfflineTabRow(icon: Icons.check_circle_outline, label: t.mobileNavHabits),
  _OfflineTabRow(icon: Icons.menu_book_outlined, label: t.mobileNavLearning),
  _OfflineTabRow(icon: Icons.checklist_outlined, label: t.mobileNavTodo),
  _OfflineTabRow(icon: Icons.more_horiz, label: t.mobileNavMore),
];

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
  const _TabSpec(this.id, this.icon, this.activeIcon);

  final String id;
  final IconData icon;
  final IconData activeIcon;
}

String _tabLabel(AppLocalizations t, String id) => switch (id) {
      'today' => t.mobileNavToday,
      'habits' => t.mobileNavHabits,
      'learning' => t.mobileNavLearning,
      'todo' => t.mobileNavTodo,
      _ => t.mobileNavMore,
    };

class _MobileBottomBar extends StatelessWidget {
  const _MobileBottomBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    const List<_TabSpec> tabs = <_TabSpec>[
      _TabSpec('today', Icons.today_outlined, Icons.today),
      _TabSpec('habits', Icons.check_circle_outline, Icons.check_circle),
      _TabSpec('learning', Icons.menu_book_outlined, Icons.menu_book),
      _TabSpec('todo', Icons.checklist_outlined, Icons.checklist),
      _TabSpec('more', Icons.more_horiz, Icons.more_horiz),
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
                            _tabLabel(t, tabs[i].id),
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
// 条目行（今日概览与记录页共用）
// =============================================================================

/// 单条计划条目的行组件。
///
/// 两个 tab 共用：今日概览不传 [onTap]（只读），记录页传 [onTap] 打开详情弹层。
/// `key` 由调用方给（中间记录页用 `mobile-records-entry-<id>`，与今日页区分）。
class MobileEntryRow extends StatelessWidget {
  /// 构造。
  const MobileEntryRow({
    super.key,
    required this.entry,
    this.onTap,
    this.statusLabel,
  });

  /// 要展示的条目。
  final PlanItemData entry;

  /// 点击行为（记录页用来打开详情弹层）。今日概览不传，保持只读。
  final VoidCallback? onTap;

  /// 状态文案由调用方传入，目前记录页与今日页都走 [AppLocalizations.mobileStatusLabel]
  /// 同一口径（`cancelled` → 「已取消」/`Cancelled`）。
  final String? statusLabel;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = L10nScope.of(context);
    final ThemeData theme = Theme.of(context);
    final bool done = entry.status == 'done';
    final String status = statusLabel ?? t.mobileStatusLabel(entry.status);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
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
                      status,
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
      ),
    );
  }
}