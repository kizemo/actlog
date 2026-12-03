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

// ---------------------------------------------------------------------------
// B44 / A2：学习计时 + 自动回填
// ---------------------------------------------------------------------------

/// 「现在」的取值通道。
///
/// 单独做成 provider 只有一个理由：**60 秒判据要可测**。widget 测试里
/// `tester.pump` 只推进 `Timer` 的虚拟时间，`DateTime.now()` 仍走真实墙钟，
/// 直接调它会让「停留 61 秒」在测试里变成真的等 61 秒。测试把本 provider
/// 覆盖成一个受控假时钟即可，生产路径仍是 [DateTime.now]。
final learningStudyClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// 学习时长阈值：进入某节后**严格超过**该秒数才算「学过」。
const int learningStudyBackfillThresholdSeconds = 60;

/// 回填时段的**下限**分钟数（B45 · D-45-a）。
///
/// 用户原话：「回填学习记录，起始时长应为 15 分钟（1 节 15 分钟）」。
/// 旧的写入口径是「实际停留多久就写多久」，停留 60 秒只得到 1–2 分钟的时段，
/// 时间轴上看不出「我学过这一节」。15 分钟是**下限而不是固定值**：真的学了
/// 25 分钟就保留 25 分钟，不压缩用户真实投入的时间。
const int learningBackfillDefaultMinutes = 15;

/// 每节的计时起点登记表（内存态，`docs/b44-plan.md` AC5 允许）。
///
/// 刻意做成**普通可变对象**而不是 `Notifier`：它既不需要被 `watch`
/// （时间本身不驱动任何 UI 重建），也不能在 widget 构建期改状态，
/// 否则会踩「build 期间改 provider」的断言。由 [learningStudyTimerProvider]
/// 持有单实例，随 `ProviderContainer` 生命周期销毁。
final class LearningStudyTimer {
  final Map<String, DateTime> _starts = <String, DateTime>{};

  /// 登记某节的进入时刻；**已有起点不覆盖** —— 视图重建（热刷新、
  /// 主题切换、上游流重发）不该把已经走过的 50 秒清零。
  void start({
    required String planId,
    required String materialId,
    required String sectionId,
    required DateTime at,
  }) {
    _starts.putIfAbsent(
      _key(planId, materialId, sectionId),
      () => at,
    );
  }

  /// 取某节的计时起点（未登记 ⇒ null）。
  DateTime? startOf({
    required String planId,
    required String materialId,
    required String sectionId,
  }) {
    return _starts[_key(planId, materialId, sectionId)];
  }

  /// 忘记某节（该节已判定过，或用户离开后不再关心）。
  void forget({
    required String planId,
    required String materialId,
    required String sectionId,
  }) {
    _starts.remove(_key(planId, materialId, sectionId));
  }

  static String _key(String planId, String materialId, String sectionId) =>
      '$planId|$materialId|$sectionId';
}

/// 全应用共享一份计时登记表。
final learningStudyTimerProvider = Provider<LearningStudyTimer>(
  (ref) => LearningStudyTimer(),
);

/// 学习回填写入器：把「这一节花掉了哪段时间」落到当天时间轴。
///
/// 桌面侧只有这一个写入口，真正的落库与幂等判定都在
/// `PlanItemRepository.createLearningBackfill`；本类只负责
/// 把时间点换算成当日分钟数、把标题空值挡在库外面。
final class LearningBackfillWriter {
  LearningBackfillWriter(this._ref);

  final Ref _ref;

  /// 写入一条学习记录；`title` 为空或时间倒退时静默跳过（返回 null）。
  ///
  /// `sectionMinutes` 是该节标称时长，用作时段的**下限**（B45 · D-45-a）：
  /// 实际停留 60 秒也至少记 [learningBackfillDefaultMinutes] 分钟；
  /// 真的学了更久则保留真实投入。为 null 时退回默认下限。
  Future<String?> write({
    required DateTime startedAt,
    required DateTime at,
    required String materialId,
    required String sectionId,
    required String title,
    int? sectionMinutes,
  }) async {
    final String trimmed = title.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final DateTime start = at.isBefore(startedAt) ? at : startedAt;
    final int startMinute = _minuteOf(start);
    final int minSpan = sectionMinutes ?? learningBackfillDefaultMinutes;
    final int actual = _minuteOf(at);
    // 不低于下限，也不把用户真实投入压缩回来。
    final int endMinute = _clampMinute(
      actual > startMinute + minSpan ? actual : startMinute + minSpan,
    );
    return _ref.read(repositoriesProvider).planItem.createLearningBackfill(
      date: _ref.read(todayProvider),
      materialId: materialId,
      sectionId: sectionId,
      title: trimmed,
      plannedStart: startMinute,
      plannedEnd: endMinute,
    );
  }

  static int _minuteOf(DateTime at) => at.hour * 60 + at.minute;

  /// 当日分钟数上限收口（23:59）。`end <= start` 由
  /// `createLearningBackfill` 的顺延兜底处理，这一层不重复实现。
  static int _clampMinute(int minute) => minute > 1439 ? 1439 : minute;
}

/// 全应用共享一份回填写入器。
final learningBackfillWriterProvider = Provider<LearningBackfillWriter>(
  (ref) => LearningBackfillWriter(ref),
);

/// 从资料清单里取学习内容标题（找不到 ⇒ 空串）。
///
/// 回填行的标题只能是**学习内容标题**：不加「回填」前缀、不用 materialId、
/// 不用分节标题 —— 时间轴上它就是一次学习。
String learningMaterialTitle(
  List<LearningMaterialData> materials,
  String materialId,
) {
  for (final LearningMaterialData material in materials) {
    if (material.id == materialId) {
      return material.title;
    }
  }
  return '';
}