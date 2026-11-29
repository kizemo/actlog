import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../shell/key_bar.dart';
import '../shell/tool_rail.dart';
import 'learning_downloaded_panel.dart';
import 'learning_favorites_panel.dart';
import 'learning_plan_section.dart';

/// 学习管理页的右轨三块（**顺序即展示顺序**）：学习计划 → 已下载 → 收藏。
///
/// 抽成顶层函数是为了让 widget test 能在不启动窗口壳的前提下按**生产同一份
/// 清单**渲染右轨（与 `app.dart` 的 `todayRailPanels()` 同口径）。
///
/// 「学习计划」直接复用既有的 [LearningPlanSection]（`showHeader: false`
/// ⇒ 面板标题由 `ShellRailPanel.title` 提供，不重复渲染模块标题）。
List<ShellRailPanel> learningRailPanels(BuildContext context) {
  final AppLocalizations t = shellLocalizationsOf(context);
  return <ShellRailPanel>[
    ShellRailPanel(
      title: t.learningPlanModuleTitle,
      child: const LearningPlanSection(showHeader: false),
    ),
    ShellRailPanel(
      title: t.learningDownloadedPanelTitle,
      child: const LearningDownloadedPanel(),
    ),
    ShellRailPanel(
      title: t.learningFavoritesPanelTitle,
      child: const LearningFavoritesPanel(),
    ),
  ];
}

/// 学习管理页的快捷键清单：**空数组**（非 `null`）。
///
/// 壳层 `LedgerShell` 的口径是 `keyHints ?? shellKeyHintsFor(t)` ——
/// 传 `null` 会回落到壳层默认清单；传**空数组**才会让右轨不再出现
/// 「快捷键」面板（`resolvedKeyHints.isNotEmpty` 为 false）。
/// 只作用于学习管理页：其它页面仍传 `null`，快捷键面板保持原样。
List<ShellKeyHint> learningKeyHints() => const <ShellKeyHint>[];
