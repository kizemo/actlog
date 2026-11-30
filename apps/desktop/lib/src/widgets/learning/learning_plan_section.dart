import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/learning_store.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../theme/app_fonts.dart';
import '../../theme/app_tokens.dart';
import 'learning_button_style.dart';
import 'learning_module_header.dart';

/// 上部模块「学习计划」。
///
/// 只列**生效中**（`status = 'active'`）的计划：W2 现盘上只有
/// `watchActivePlans`，`b19-plan` §14.16 要求的 `watchAllPlans` 尚未落盘，
/// 本棒不擅自扩写 `packages/` 写集（缺口已登记进报告）。
///
/// 每行：资料标题 + 每周学习日 + 每日时长 + 进度 + 「立刻学习 / 结束」。
///
/// B35（`docs/b35-plan.md` §3.4-4）：「暂停」按钮**删除**（`b35-plan` D-35-i），
/// 换成「立刻学习」—— 点它切到学习页的「学习」标签并定位到第一个未完成的节。
/// `learningPlanPause` 键本身保留不删（键表只增不减）。
class LearningPlanSection extends ConsumerWidget {
  /// 创建「学习计划」模块。
  ///
  /// [showHeader] 为 `false` 时**不渲染模块标题** —— 用于右轨复用本模块的
  /// 场景（面板标题由 `ShellRailPanel.title` 提供，避免标题渲染两遍）。
  const LearningPlanSection({this.showHeader = true, super.key});

  /// 是否渲染「学习计划」模块标题。
  final bool showHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeTokens t = context.tokens;
    final AppLocalizations l10n = ref.watch(appLocalizationsProvider);
    final AsyncValue<List<LearningPlanData>> plansAsync = ref.watch(
      learningActivePlansProvider,
    );
    final AsyncValue<List<LearningMaterialData>> materialsAsync = ref.watch(
      learningMaterialsProvider(null),
    );

    final List<LearningPlanData> plans =
        plansAsync.asData?.value ?? const <LearningPlanData>[];
    final List<LearningMaterialData> materials =
        materialsAsync.asData?.value ?? const <LearningMaterialData>[];
    final bool failed = plansAsync.hasError || materialsAsync.hasError;
    final bool ready = plansAsync.hasValue && materialsAsync.hasValue;

    Widget body;
    if (failed) {
      body = Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const ValueKey<String>('learning-plan-error'),
          style: learningTextButtonStyle(context),
          onPressed: () {
            ref.invalidate(learningActivePlansProvider);
            ref.invalidate(learningMaterialsProvider(null));
          },
          child: Text(l10n.learningErrorRetry),
        ),
      );
    } else if (!ready) {
      // 流尚未出值（内存库下极快）：不渲染骨架，避免闪一屏假内容。
      body = const SizedBox.shrink();
    } else if (plans.isEmpty) {
      // 缺口：W3 的 46 条键里没有「暂无学习计划」类空态键（键表已冻结，不加键）
      // ⇒ 用入口动作文案做弱化提示，指向下方「学习资源」里的加入按钮。
      body = Text(
        l10n.learningPlanAdd,
        key: const ValueKey<String>('learning-plan-empty'),
        style: TextStyle(
          fontFamily: AppFonts.body,
          fontFamilyFallback: AppFonts.bodyFallback,
          fontSize: 12,
          height: 1.4,
          color: t.meta,
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final LearningPlanData plan in plans)
            _LearningPlanRow(
              plan: plan,
              materialTitle: _materialTitle(materials, plan.materialId),
            ),
        ],
      );
    }

    return Column(
      key: const ValueKey<String>('learning-plan-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (showHeader) ...<Widget>[
          LearningModuleHeader(title: l10n.learningPlanModuleTitle),
          const SizedBox(height: AppTokens.gapCard),
        ],
        body,
      ],
    );
  }
}

String _materialTitle(List<LearningMaterialData> materials, String materialId) {
  for (final LearningMaterialData m in materials) {
    if (m.id == materialId) {
      return m.title;
    }
  }
  return '';
}

String _weekdayText(AppLocalizations l10n, int weekdayMask) {
  final List<String> days = <String>[];
  for (int iso = 1; iso <= 7; iso++) {
    if ((weekdayMask & WeekdayMask.bitOf(iso)) != 0) {
      days.add(l10n.domainWeekdayFull[iso - 1]);
    }
  }
  return days.join(' · ');
}

/// 单条计划行：进度是派生量，单独订 [`learningPlanProgressProvider`]。
class _LearningPlanRow extends ConsumerWidget {
  const _LearningPlanRow({required this.plan, required this.materialTitle});

  final LearningPlanData plan;
  final String materialTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeTokens t = context.tokens;
    final AppLocalizations l10n = ref.watch(appLocalizationsProvider);
    final LearningRepository repo = ref.watch(learningRepositoryProvider);
    final LearningPlanProgress? progress = ref
        .watch(learningPlanProgressProvider(plan.id))
        .asData
        ?.value;

    final String schedule =
        '${_weekdayText(l10n, plan.weekdayMask)}'
        ' · ${l10n.learningSectionMinutes(plan.dailyMinutes)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.gapCard),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (materialTitle.isNotEmpty)
                  Text(
                    materialTitle,
                    key: ValueKey<String>('learning-plan-item-${plan.id}'),
                    style: TextStyle(
                      fontFamily: AppFonts.body,
                      fontFamilyFallback: AppFonts.bodyFallback,
                      fontSize: 14,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  schedule,
                  style: TextStyle(
                    fontFamily: AppFonts.mono,
                    fontFamilyFallback: AppFonts.monoFallback,
                    fontSize: 11,
                    height: 1.4,
                    color: t.meta,
                  ),
                ),
                if (progress != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    progress.isComplete
                        ? l10n.learningPlanProgressDone
                        : l10n.learningMaterialProgress(
                            progress.doneSections,
                            progress.totalSections,
                          ),
                    key: ValueKey<String>('learning-plan-progress-${plan.id}'),
                    style: TextStyle(
                      fontFamily: AppFonts.body,
                      fontFamilyFallback: AppFonts.bodyFallback,
                      fontSize: 12,
                      height: 1.4,
                      color: t.ink2,
                    ),
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            key: ValueKey<String>('learning-plan-start-${plan.id}'),
            style: learningTextButtonStyle(context, active: true),
            onPressed: () => ref
                .read(learningPageControllerProvider.notifier)
                .studyNow(planId: plan.id, materialId: plan.materialId),
            child: Text(l10n.learningStartNow),
          ),
          TextButton(
            key: ValueKey<String>('learning-plan-end-${plan.id}'),
            style: learningTextButtonStyle(context),
            onPressed: () => unawaited(
              repo.setPlanStatus(plan.id, LearningPlanStatus.done),
            ),
            child: Text(l10n.learningPlanRemove),
          ),
        ],
      ),
    );
  }
}