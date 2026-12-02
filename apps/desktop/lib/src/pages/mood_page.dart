import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers.dart';
import '../theme/app_fonts.dart';
import '../theme/app_tokens.dart';

/// 心态页（B42 / B1 占位页）。
///
/// 用户第 4 组指令：左导航新增第 9 项「心态」，页面本体**下一轮**再做设计，
/// 本轮只落一个可渲染、可被 `app.dart` 的 `'mood'` 分支命中的占位内容体。
/// 正文只有标题 + 一句「下一轮完成设计」，不放任何交互控件。
///
/// 本页是壳内**内容体**，不自建 `Scaffold`：滚动由 `LedgerPaper` 负责。
/// 不复用 `widgets/mood_section.dart` 的 `MoodSection`（那是今日页的情绪卡，
/// 与「心态」页不是同一件事）。
class MoodPage extends ConsumerWidget {
  /// 创建心态页。
  const MoodPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AppLocalizations t = ref.watch(appLocalizationsProvider);
    final ThemeTokens tokens = context.tokens;

    return Material(
      type: MaterialType.transparency,
      child: Column(
        key: const ValueKey<String>('mood-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            t.shellNavMood,
            style: theme.textTheme.titleLarge?.copyWith(
              fontFamily: AppFonts.body,
              fontFamilyFallback: AppFonts.bodyFallback,
              color: tokens.ink,
            ),
          ),
          const SizedBox(height: AppTokens.gapSec),
          Text(
            t.moodPlaceholder,
            key: const ValueKey<String>('mood-page-placeholder'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFamily: AppFonts.body,
              fontFamilyFallback: AppFonts.bodyFallback,
              color: tokens.ink2,
            ),
          ),
        ],
      ),
    );
  }
}