// =============================================================================
// 移动端首屏（B58 W1）· 壳与探针（B60 W1 / B70 W1 两次拆分后）
// =============================================================================
// 原 1,127 行单文件按职责拆分（B60 W1 拆五个；B63 W2 扩到 5 tab 再拆两个，
// W3 换第 2 / 3 位；B69 W3-C2 在 todo 与 more 之间插入 sync，底栏 6 tab；
// B70 W1 再把兜底页 / 底栏 / 条目行拆成三份，本文件只剩壳与探针）：
//   * mobile_home.dart —— 本文件：壳 `MobileShellHome` / 启动探针 / 启动日志常量
//   * mobile_offline_shell.dart —— 兜底页 `MobileShellOffline`（B70 W1 拆出）
//   * mobile_bottom_bar.dart —— 底栏 `MobileBottomBar`（B70 W1 拆出）
//   * mobile_entry_row.dart —— 共用行组件 `MobileEntryRow`（B70 W1 拆出）
//   * mobile_today_tab / habits / learning / todo / sync / more_tab.dart —— 六个 tab，按序
//   * mobile_brand_head.dart（手机端品牌头）/ mobile_entry_detail_sheet.dart（详情弹层）
//   * mobile_records_tab.dart / mobile_capture_tab.dart —— 记录、快速记一条（不在底栏）
//
// 本文件继续 `export` 拆出去的文件：`package:fluxlog/src/mobile/mobile_home.dart`
// 这条 import 路径仍能拿到全部公开符号（b58 / b63 的 tab 数断言随 B69 接线更新）。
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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../providers.dart';
import 'mobile_brand_head.dart';
import 'mobile_bottom_bar.dart';
import 'mobile_data.dart';
import 'mobile_habit_sheet.dart';
import 'mobile_habits_tab.dart';
import 'mobile_learning_tab.dart';
import 'mobile_more_tab.dart';
import 'mobile_sync_tab.dart';
import 'mobile_today_tab.dart';
import 'mobile_todo_tab.dart';

export 'mobile_bottom_bar.dart';
export 'mobile_capture_tab.dart';
export 'mobile_entry_detail_sheet.dart';
export 'mobile_entry_row.dart';
export 'mobile_habit_sheet.dart';
export 'mobile_habits_tab.dart';
export 'mobile_learning_tab.dart';
export 'mobile_more_tab.dart';
export 'mobile_offline_shell.dart';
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
            MobileSyncTab(),
            MobileMoreTab(),
          ],
        ),
      ),
      bottomNavigationBar: MobileBottomBar(
        index: _index,
        onSelect: (int next) => setState(() => _index = next),
      ),
      // B63 W4b 诉求 1：习惯页底栏上方的 + 按钮（实现见 mobile_habit_sheet.dart）。
      floatingActionButton: mobileHabitsFab(context, _index),
    );
  }
}