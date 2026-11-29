import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers.dart';
import '../theme/app_fonts.dart';
import '../theme/app_tokens.dart';
import '../widgets/learning/learning_plan_section.dart';
import '../widgets/learning/learning_resource_section.dart';

/// 学习管理页（B32 W4 真页面，替换 B16 的占位内容体）。
///
/// 结构按用户当轮规格（`docs/b32-plan.md` §1，优先级高于 `b19-plan` §14.2）：
/// **上部「学习计划」→ 下部「学习资源」**；学习资源的分类用**纵向标签**。
///
/// 本页是壳内**内容体**，不自建 `Scaffold`：滚动由 `LedgerPaper` 负责。
/// 数据只走 [`learning_store`] 里的 provider（W2 已冻结的 `LearningRepository`）。
class LearningPage extends ConsumerWidget {
  /// 创建学习管理页。
  const LearningPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeTokens t = context.tokens;
    final AppLocalizations l10n = ref.watch(appLocalizationsProvider);
    final TextTheme text = Theme.of(context).textTheme;

    return Column(
      key: const ValueKey<String>('learning-page-root'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          l10n.learningPageTitle,
          style: text.titleLarge?.copyWith(
            fontFamily: AppFonts.body,
            fontFamilyFallback: AppFonts.bodyFallback,
            color: t.ink,
          ),
        ),
        const SizedBox(height: AppTokens.gapSec),
        const LearningPlanSection(),
        const SizedBox(height: AppTokens.gapSec),
        const LearningResourceSection(),
      ],
    );
  }
}