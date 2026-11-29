import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// 学习管理页的数据通道（只消费 W2 落盘的 `LearningRepository`）。
///
/// 纪律：
/// * 读侧一律走 `StreamProvider`（drift 流，随库变更自动重发）；
/// * **不**在界面层缓存第二真源 —— 进度是派生量，来自 `watchPlanProgress`；
/// * 写侧只有 [learningRepositoryProvider] 暴露的仓储方法，界面不自己拼 SQL。
final learningRepositoryProvider = Provider<LearningRepository>(
  (ref) => ref.watch(repositoriesProvider).learning,
);

/// 未归档的学习分类（仓储已按 `sortOrder` 升序排序）。
final learningCategoriesProvider = StreamProvider<List<LearningCategoryData>>(
  (ref) => ref.watch(learningRepositoryProvider).watchCategories(),
);

/// 未归档的学习资料；`categoryId == null` ⇒ 全部。
final learningMaterialsProvider =
    StreamProvider.family<List<LearningMaterialData>, String?>((
      ref,
      String? categoryId,
    ) {
      return ref
          .watch(learningRepositoryProvider)
          .watchMaterials(categoryId: categoryId);
    });

/// 某资料的全部分节（按 `sortOrder` 升序）。
final learningSectionsProvider =
    StreamProvider.family<List<LearningSectionData>, String>((
      ref,
      String materialId,
    ) {
      return ref
          .watch(learningRepositoryProvider)
          .watchSections(materialId);
    });

/// 生效中（`status = 'active'`）的学习计划。
///
/// 说明：W2 现盘上只有 `watchActivePlans`，`b19-plan` §14.16 要求的
/// `watchAllPlans`（含 paused / done）尚未落盘 ⇒ 页面「学习计划」模块
/// 只列生效中的计划，**不擅自扩写 packages 写集**。
final learningActivePlansProvider = StreamProvider<List<LearningPlanData>>(
  (ref) => ref.watch(learningRepositoryProvider).watchActivePlans(),
);

/// 单个计划的进度派生量（已学 / 总节数）。
final learningPlanProgressProvider =
    StreamProvider.family<LearningPlanProgress, String>((ref, String planId) {
      return ref.watch(learningRepositoryProvider).watchPlanProgress(planId);
    });

/// 本周一的 `YYYY-MM-DD`（ISO 周；按本地日历日推算，不用 UTC）。
final learningWeekStartProvider = Provider<String>((ref) {
  final DateTime today = DateTime.parse(ref.watch(todayProvider));
  // `DateTime.weekday`：1 = 周一 … 7 = 周日。
  final DateTime monday = DateTime(
    today.year,
    today.month,
    today.day - (today.weekday - 1),
  );
  return learningIsoDate(monday);
});

/// 把日期格式化成 `YYYY-MM-DD`（本地日历日，零填充）。
///
/// 不引 `intl`：只有一处格式化需求，且必须与仓储的 `isoDate` 口径一致。
String learningIsoDate(DateTime day) {
  final String month = day.month.toString().padLeft(2, '0');
  final String date = day.day.toString().padLeft(2, '0');
  return '${day.year.toString().padLeft(4, '0')}-$month-$date';
}