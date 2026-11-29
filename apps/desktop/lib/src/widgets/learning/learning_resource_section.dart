import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/learning_store.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../theme/app_fonts.dart';
import '../../theme/app_tokens.dart';
import 'add_learning_plan_dialog.dart';
import 'learning_button_style.dart';
import 'learning_module_header.dart';

/// 下部模块「学习资源」。
///
/// 布局：左侧**纵向分类标签**（用户当轮规格，替代 `b19-plan` §14.4 的横向
/// chips）+ 一条 1px `hairSoft` 竖线 + 右侧资料列表。
///
/// 交互键沿用 §8.1 冻结名（`learning-category-all` /
/// `learning-category-chip-<id>`），只换视觉形态，键名不动。
class LearningResourceSection extends ConsumerStatefulWidget {
  /// 创建「学习资源」模块。
  const LearningResourceSection({super.key});

  @override
  ConsumerState<LearningResourceSection> createState() =>
      _LearningResourceSectionState();
}

class _LearningResourceSectionState
    extends ConsumerState<LearningResourceSection> {
  /// `null` = 「全部」。
  String? _categoryId;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = context.tokens;
    final AppLocalizations l10n = ref.watch(appLocalizationsProvider);
    final AsyncValue<List<LearningCategoryData>> categoriesAsync = ref.watch(
      learningCategoriesProvider,
    );
    final AsyncValue<List<LearningMaterialData>> materialsAsync = ref.watch(
      learningMaterialsProvider(null),
    );
    final AsyncValue<List<LearningPlanData>> plansAsync = ref.watch(
      learningActivePlansProvider,
    );

    final List<LearningCategoryData> categories =
        categoriesAsync.asData?.value ?? const <LearningCategoryData>[];
    final List<LearningMaterialData> materials =
        materialsAsync.asData?.value ?? const <LearningMaterialData>[];
    final List<LearningPlanData> plans =
        plansAsync.asData?.value ?? const <LearningPlanData>[];

    final String? selected = _categoryId;
    final List<LearningMaterialData> visible = selected == null
        ? materials
        : materials
              .where((LearningMaterialData m) => m.categoryId == selected)
              .toList(growable: false);

    return Column(
      key: const ValueKey<String>('learning-resource-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        LearningModuleHeader(title: l10n.learningResourcesModuleTitle),
        const SizedBox(height: AppTokens.gapCard),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 168,
              padding: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: t.hairSoft)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    l10n.learningCategoryTabsTitle,
                    style: TextStyle(
                      fontFamily: AppFonts.body,
                      fontFamilyFallback: AppFonts.bodyFallback,
                      fontSize: 11,
                      height: 1.4,
                      color: t.meta,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _CategoryTab(
                    buttonKey: const ValueKey<String>('learning-category-all'),
                    indicatorKey: const ValueKey<String>(
                      'learning-category-tab-indicator-all',
                    ),
                    label: l10n.learningCategoryAll,
                    active: selected == null,
                    onTap: () => setState(() => _categoryId = null),
                  ),
                  for (final LearningCategoryData category in categories)
                    _CategoryTab(
                      buttonKey: ValueKey<String>(
                        'learning-category-chip-${category.id}',
                      ),
                      indicatorKey: ValueKey<String>(
                        'learning-category-tab-indicator-${category.id}',
                      ),
                      label: category.name,
                      active: selected == category.id,
                      onTap: () =>
                          setState(() => _categoryId = category.id),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppTokens.gapCard),
            Expanded(
              child: _materialColumn(
                context: context,
                l10n: l10n,
                visible: visible,
                all: materials,
                categories: categories,
                plans: plans,
                ready: materialsAsync.hasValue,
                failed: materialsAsync.hasError,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _materialColumn({
    required BuildContext context,
    required AppLocalizations l10n,
    required List<LearningMaterialData> visible,
    required List<LearningMaterialData> all,
    required List<LearningCategoryData> categories,
    required List<LearningPlanData> plans,
    required bool ready,
    required bool failed,
  }) {
    if (failed) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const ValueKey<String>('learning-material-error'),
          style: learningTextButtonStyle(context),
          onPressed: () => ref.invalidate(learningMaterialsProvider(null)),
          child: Text(l10n.learningErrorRetry),
        ),
      );
    }
    if (!ready) {
      return const SizedBox.shrink();
    }
    if (all.isEmpty) {
      return _emptyNote(context, 'learning-material-empty', l10n.learningMaterialEmpty);
    }
    if (visible.isEmpty) {
      return _emptyNote(
        context,
        'learning-category-empty',
        l10n.learningCategoryEmpty,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final LearningMaterialData material in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.gapCard),
            child: _LearningMaterialCard(
              material: material,
              categoryName: _categoryName(categories, material.categoryId),
              plan: _activePlanOf(plans, material.id),
            ),
          ),
      ],
    );
  }

  Widget _emptyNote(BuildContext context, String keySuffix, String text) {
    final ThemeTokens t = context.tokens;
    return Text(
      text,
      key: ValueKey<String>(keySuffix),
      style: TextStyle(
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
        fontSize: 12,
        height: 1.4,
        color: t.meta,
      ),
    );
  }
}

String? _categoryName(List<LearningCategoryData> categories, String categoryId) {
  for (final LearningCategoryData c in categories) {
    if (c.id == categoryId) {
      return c.name;
    }
  }
  return null;
}

LearningPlanData? _activePlanOf(List<LearningPlanData> plans, String materialId) {
  for (final LearningPlanData p in plans) {
    if (p.materialId == materialId) {
      return p;
    }
  }
  return null;
}

/// 纵向分类标签：选中态 = `inkWash` 底 + 左侧 3px `ink` 指示条 + `w600`。
///
/// 指示条用独立 `ColoredBox`（不用 `BoxDecoration` 的非均匀 border —— 与
/// `borderRadius` 同时出现会 assert）。
class _CategoryTab extends StatelessWidget {
  const _CategoryTab({
    required this.buttonKey,
    required this.indicatorKey,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final Key buttonKey;
  final Key indicatorKey;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = context.tokens;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ColoredBox(
            key: indicatorKey,
            color: active ? t.ink : Colors.transparent,
            child: const SizedBox(width: 3),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextButton(
              key: buttonKey,
              style: learningTextButtonStyle(context, active: active),
              onPressed: onTap,
              child: Text(label),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一张学习资料卡：标题 + 分类 + 分节/总时长 + 进度 + 「加入学习计划」。
class _LearningMaterialCard extends ConsumerWidget {
  const _LearningMaterialCard({
    required this.material,
    required this.categoryName,
    required this.plan,
  });

  final LearningMaterialData material;
  final String? categoryName;
  final LearningPlanData? plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeTokens t = context.tokens;
    final AppLocalizations l10n = ref.watch(appLocalizationsProvider);
    final List<LearningSectionData> sections =
        ref.watch(learningSectionsProvider(material.id)).asData?.value ??
        const <LearningSectionData>[];
    final LearningPlanData? activePlan = plan;

    return Container(
      key: ValueKey<String>('learning-material-item-${material.id}'),
      decoration: BoxDecoration(
        color: t.card,
        border: Border.all(color: t.hairStrong),
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            material.title,
            key: ValueKey<String>('learning-material-title-${material.id}'),
            style: TextStyle(
              fontFamily: AppFonts.body,
              fontFamilyFallback: AppFonts.bodyFallback,
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.w600,
              color: t.ink,
            ),
          ),
          if (categoryName != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              categoryName!,
              key: ValueKey<String>(
                'learning-material-category-${material.id}',
              ),
              style: TextStyle(
                fontFamily: AppFonts.body,
                fontFamilyFallback: AppFonts.bodyFallback,
                fontSize: 11,
                height: 1.4,
                color: t.meta,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${l10n.learningMaterialSectionCount(sections.length)}'
            ' · ${l10n.learningMaterialTotalMinutes(material.totalMinutes)}',
            key: ValueKey<String>('learning-material-meta-${material.id}'),
            style: TextStyle(
              fontFamily: AppFonts.mono,
              fontFamilyFallback: AppFonts.monoFallback,
              fontSize: 11,
              height: 1.4,
              color: t.meta,
            ),
          ),
          const SizedBox(height: 8),
          if (activePlan == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: ValueKey<String>('learning-plan-add-${material.id}'),
                style: learningTextButtonStyle(context, active: true),
                onPressed: () => _openDialog(context, l10n),
                child: Text(l10n.learningPlanAdd),
              ),
            )
          else ...<Widget>[
            _MaterialPlanLine(plan: activePlan),
            const SizedBox(height: 4),
            Text(
              l10n.learningMaterialInPlan,
              key: ValueKey<String>(
                'learning-material-in-plan-${material.id}',
              ),
              style: TextStyle(
                fontFamily: AppFonts.body,
                fontFamilyFallback: AppFonts.bodyFallback,
                fontSize: 11,
                height: 1.4,
                color: t.accentInk,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openDialog(BuildContext context, AppLocalizations l10n) async {
    final bool? created = await showDialog<bool>(
      context: context,
      builder: (BuildContext _) => AddLearningPlanDialog(material: material),
    );
    if (created != true || !context.mounted) {
      return;
    }
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(l10n.learningPlanCreated)));
  }
}

/// 资料卡上的计划进度（派生量，按计划 id 订阅）。
class _MaterialPlanLine extends ConsumerWidget {
  const _MaterialPlanLine({required this.plan});

  final LearningPlanData plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeTokens t = context.tokens;
    final AppLocalizations l10n = ref.watch(appLocalizationsProvider);
    final LearningPlanProgress? progress = ref
        .watch(learningPlanProgressProvider(plan.id))
        .asData
        ?.value;
    if (progress == null) {
      return const SizedBox.shrink();
    }
    return Text(
      progress.isComplete
          ? l10n.learningPlanProgressDone
          : l10n.learningMaterialProgress(
              progress.doneSections,
              progress.totalSections,
            ),
      key: ValueKey<String>('learning-material-progress-${plan.id}'),
      style: TextStyle(
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
        fontSize: 12,
        height: 1.4,
        color: t.ink2,
      ),
    );
  }
}