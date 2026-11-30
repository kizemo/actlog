import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/foundation.dart';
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

// ---------------------------------------------------------------------------
// B35：学习页的两个标签页 + 当前学习对象（跨组件共享）
// ---------------------------------------------------------------------------

/// 学习页的两个标签页（`docs/b35-plan.md` §3.4-1）。
enum LearningPageTab {
  /// 「学习管理」：标题 + 学习资源列表（B34 的既有内容）。
  manage,

  /// 「学习」：按分节推进的学习视图。
  study,
}

/// 学习页共享状态：当前标签页 + 当前学习对象（计划 / 资料 / 分节）。
///
/// 只承载**意图**，不缓存任何派生量：
/// * 分节完成状态一律来自 [learningSectionProgressProvider]（仓储
///   `watchSectionProgress`，快照口径）；
/// * 进度文字来自同一份快照 —— 不建第二真源。
@immutable
final class LearningPageState {
  /// 创建快照。
  const LearningPageState({
    this.tab = LearningPageTab.manage,
    this.planId,
    this.materialId,
    this.sectionId,
  });

  /// 当前标签页。
  final LearningPageTab tab;

  /// 当前学习计划 id（null = 由视图取第一条生效中的计划）。
  final String? planId;

  /// 当前学习资料 id（null = 跟随计划）。
  final String? materialId;

  /// 打开时要定位的分节 id（null = 第一个未完成的节；全完成 ⇒ 最后一节）。
  final String? sectionId;
}

/// 学习页状态机：右轨「立刻学习」与中间界面共用。
///
/// 用 Riverpod `Notifier`（不是全局可变单例）：测试里每个 `ProviderContainer`
/// 一份独立状态，互不串味。
final class LearningPageController extends Notifier<LearningPageState> {
  @override
  LearningPageState build() => const LearningPageState();

  /// 切换标签页；保留当前学习对象，切回来不丢上下文。
  void selectTab(LearningPageTab tab) {
    if (state.tab == tab) {
      return;
    }
    state = LearningPageState(
      tab: tab,
      planId: state.planId,
      materialId: state.materialId,
      sectionId: state.sectionId,
    );
  }

  /// 「立刻学习」：切到「学习」页 + 打开该计划的资料 + 定位第一个未完成节。
  ///
  /// `sectionId` 显式置 null ⇒ 定位交给视图按**库里真实的**完成状态算
  /// （全完成 ⇒ 最后一节），这样「点按钮」与「按标签切过去」走同一条路径。
  void studyNow({required String planId, required String materialId}) {
    state = LearningPageState(
      tab: LearningPageTab.study,
      planId: planId,
      materialId: materialId,
    );
  }

  /// 跳到某分节（上一节 / 下一节 / 目录条目共用）。
  void openSection(String sectionId) {
    state = LearningPageState(
      tab: LearningPageTab.study,
      planId: state.planId,
      materialId: state.materialId,
      sectionId: sectionId,
    );
  }
}

/// 学习页共享状态（当前标签页 / 当前学习对象 / 当前节）。
final learningPageControllerProvider =
    NotifierProvider<LearningPageController, LearningPageState>(
      LearningPageController.new,
    );

/// 某计划在某资料下的全部分节 + 学习状态（W2 `watchSectionProgress` 的流）。
///
/// 键是 `(planId, materialId)` 记录 —— 记录自带值相等 ⇒ family 缓存命中正确。
final learningSectionProgressProvider =
    StreamProvider.family<
      List<LearningSectionProgress>,
      ({String planId, String materialId})
    >((Ref ref, ({String planId, String materialId}) key) {
      return ref
          .watch(learningRepositoryProvider)
          .watchSectionProgress(key.planId, key.materialId);
    });