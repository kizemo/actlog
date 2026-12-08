// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 学习「分节进度 + 标记已学」门禁（B35 · W2）
// =============================================================================
// 验的是「错了不会报错、只是悄悄算错」的行为：
//   1. 分节按 `sort_order` 升序返回（顺序错 ⇒ 目录与上一节/下一节全乱）；
//   2. `done` **逐分节**判定：某个分节没有 done 日程 ⇒ 它的 done 必须为
//      false。负样本鉴别力：好样本必须真的命中，否则「0 命中」是废话；
//   3. `markSectionDone` 写完立刻读回 `done = true`；
//   4. `markSectionDone` 幂等：重复调用不新增第二条同 (plan, day, section)
//      的日程；
//   5. 资料没有分节 ⇒ 空列表（不是抛错）；
//   6. 只读列表方法**不写库**：调用前后该计划的日程行数与内容逐字不变。
//
// 坏样本一律成对出现：抛错的那一条旁边必定有一条同名但合法的调用成功，
// 否则「抛错」可能只是个语法错误。
// =============================================================================

import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
// 只取 `Value`（drift 的列值包装）—— 避免把整个 drift API 引进测试面。
import 'package:drift/drift.dart' show Value;
import 'package:test/test.dart';

const String _device = 'dev-test';

/// 2026-11-09 是周一；本周为 11-09（一）… 11-15（日）。
const String _weekStart = '2026-11-09';
const String _monday = '2026-11-09';

void main() {
  late FluxLogDatabase db;
  late FluxLogRepositories repos;

  setUp(() {
    db = openInMemoryFluxLogDatabase();
    repos = FluxLogRepositories(db, deviceId: _device);
  });

  tearDown(() async {
    await db.close();
  });

  /// 建一份资料并把分节摊好，返回 (资料 id, 分节 id 列表)。
  Future<(String, List<String>)> makeMaterial({
    String title = '100小词走天下',
    String categoryName = '语言',
    List<int> minutes = const <int>[15, 15, 15, 15],
  }) async {
    final String categoryId =
        await repos.learning.upsertCategory(name: categoryName);
    final String materialId = await repos.learning.upsertMaterial(
      categoryId: categoryId,
      title: title,
    );
    await repos.learning.replaceSections(
      materialId,
      <LearningSectionDraft>[
        for (var i = 0; i < minutes.length; i++)
          LearningSectionDraft(title: '第${i + 1}节', minutes: minutes[i]),
      ],
    );
    final List<LearningSectionData> sections =
        await repos.learning.watchSections(materialId).first;
    return (materialId, sections.map((s) => s.id).toList(growable: false));
  }

  /// 建一个「周一、每天 15 分钟」的计划，返回计划 id。
  Future<String> makePlan(
    String materialId, {
    int dailyMinutes = 15,
  }) {
    return repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: dailyMinutes,
      startDay: _weekStart,
    );
  }

  // ---------------------------------------------------------------------------
  // 1. 排序
  // ---------------------------------------------------------------------------

  test('分节按 sort_order 升序返回（顺序错 ⇒ 目录与导航全乱）', () async {
    final (String materialId, List<String> sectionIds) = await makeMaterial();
    final String planId = await makePlan(materialId);

    // 故意把 sort_order 改成与**插入顺序 / id 顺序**都不同的次序：
    // 只有真正按 sort_order 排，才能拿到下面这个顺序。
    const List<int> shuffled = <int>[30, 10, 20, 40];
    for (var i = 0; i < sectionIds.length; i++) {
      await (db.update(db.learningSection)
            ..where((t) => t.id.equals(sectionIds[i])))
          .write(
        LearningSectionCompanion(sortOrder: Value<int>(shuffled[i])),
      );
    }

    final List<LearningSectionProgress> progress =
        await repos.learning.listSectionProgress(planId, materialId);

    expect(progress, hasLength(4));
    expect(
      progress.map((p) => p.sortOrder).toList(),
      <int>[10, 20, 30, 40],
      reason: '必须按 sort_order 升序',
    );
    expect(
      progress.map((p) => p.sectionId).toList(),
      <String>[sectionIds[1], sectionIds[2], sectionIds[0], sectionIds[3]],
      reason: '排序结果必须跟着 sort_order 走，不能是插入顺序或 id 顺序',
    );
    expect(
      progress.map((p) => p.title).toList(),
      <String>['第2节', '第3节', '第1节', '第4节'],
    );
    expect(progress.map((p) => p.minutes).toList(), <int>[15, 15, 15, 15]);
  });

  // ---------------------------------------------------------------------------
  // 2. done 逐分节判定（含负样本鉴别力）
  // ---------------------------------------------------------------------------

  test('done 逐分节判定：只有存在 done 日程的那一节为 true', () async {
    final (String materialId, List<String> sectionIds) =
        await makeMaterial(minutes: const <int>[15, 15, 15]);
    final String planId = await makePlan(materialId);

    // 负样本：分节都在，但**一条 done 日程都没有** ⇒ 全部 done = false。
    List<LearningSectionProgress> progress =
        await repos.learning.listSectionProgress(planId, materialId);
    expect(progress, hasLength(3), reason: '判据有牙：分节必须真的存在');
    expect(
      progress.every((p) => !p.done),
      isTrue,
      reason: '没有 done 日程时任何分节都不得报 done',
    );

    // 好样本：排一条日程并打钩 ⇒ 只有那一节变 true。
    await repos.learning.ensureWeek(_weekStart);
    final LearningSessionData session =
        (await repos.learning.watchDay(_monday).first).single;
    await repos.learning.setSessionStatus(
      session.id,
      LearningSessionStatus.done,
    );

    progress = await repos.learning.listSectionProgress(planId, materialId);
    final Set<String> doneIds = progress
        .where((p) => p.done)
        .map((p) => p.sectionId)
        .toSet();
    expect(
      doneIds,
      <String>{session.sectionId},
      reason: '判据有牙：好样本必须真的命中，且不得把别的分节带成 true',
    );
    expect(progress.where((p) => !p.done), hasLength(2));
    expect(sectionIds.length, 3);
  });

  test('负样本：日程存在但状态是 planned ⇒ done 仍为 false', () async {
    final (String materialId, List<String> _) =
        await makeMaterial(minutes: const <int>[15, 15]);
    final String planId = await makePlan(materialId);

    await repos.learning.ensureWeek(_weekStart);
    final LearningSessionData session =
        (await repos.learning.watchDay(_monday).first).single;
    expect(session.status, LearningSessionStatus.planned.code);

    final List<LearningSectionProgress> progress =
        await repos.learning.listSectionProgress(planId, materialId);
    expect(progress, hasLength(2));
    expect(
      progress.where((p) => p.done),
      isEmpty,
      reason: 'planned 的日程不等于「已学」',
    );
  });

  test('负样本：另一个计划的 done 日程不得算到本计划头上', () async {
    final (String materialId, List<String> _) =
        await makeMaterial(minutes: const <int>[15, 15]);
    final String planA = await makePlan(materialId);
    final String planB = await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.wednesday,
      dailyMinutes: 15,
      startDay: '2026-11-11',
    );

    // 计划 B 排一条并打钩；计划 A 在这一周里只有一条 planned 日程。
    await repos.learning.ensureWeek('2026-11-11');
    final LearningSessionData session =
        (await repos.learning.watchDay('2026-11-11').first).single;
    await repos.learning.setSessionStatus(
      session.id,
      LearningSessionStatus.done,
    );

    final List<LearningSectionProgress> forB =
        await repos.learning.listSectionProgress(planB, materialId);
    expect(forB.where((p) => p.done), hasLength(1), reason: '判据有牙');

    final List<LearningSectionProgress> forA =
        await repos.learning.listSectionProgress(planA, materialId);
    expect(
      forA.where((p) => p.done),
      isEmpty,
      reason: 'done 是**该计划下**的状态，不得跨计划串味',
    );
  });

  // ---------------------------------------------------------------------------
  // 3. markSectionDone 写完立刻读回
  // ---------------------------------------------------------------------------

  test('markSectionDone：没有日程 ⇒ 补一条 done 日程，读回 done = true', () async {
    final (String materialId, List<String> sectionIds) =
        await makeMaterial(minutes: const <int>[15, 20]);
    final String planId = await makePlan(materialId);
    final String sectionId = sectionIds.first;

    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionId,
      day: _monday,
    );

    final List<LearningSectionProgress> progress =
        await repos.learning.listSectionProgress(planId, materialId);
    expect(
      progress.firstWhere((p) => p.sectionId == sectionId).done,
      isTrue,
      reason: '写完必须立刻读回 done = true',
    );
    expect(
      progress.firstWhere((p) => p.sectionId == sectionIds[1]).done,
      isFalse,
      reason: '别的分节不得跟着变 done',
    );

    final List<LearningSessionData> day =
        await repos.learning.watchDay(_monday).first;
    expect(day, hasLength(1));
    expect(day.single.sectionId, sectionId);
    expect(day.single.minutes, 15, reason: 'minutes 取该分节的时长');
    expect(day.single.status, LearningSessionStatus.done.code);
    expect(day.single.completedAt, isNotNull);
    expect(day.single.sortOrder, 0, reason: '当天没有别的日程 ⇒ 排在第 0 位');
  });

  test('markSectionDone：sort_order 接在当天已有条数之后', () async {
    final (String materialId, List<String> sectionIds) =
        await makeMaterial(minutes: const <int>[15, 15]);
    final String planId = await makePlan(materialId);

    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionIds[0],
      day: _monday,
    );
    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionIds[1],
      day: _monday,
    );

    final List<LearningSessionData> day =
        await repos.learning.watchDay(_monday).first;
    expect(day, hasLength(2));
    expect(day.map((r) => r.sortOrder).toList(), <int>[0, 1]);
  });

  test('markSectionDone：已有 planned 日程 ⇒ 就地置 done，不新增第二条', () async {
    final (String materialId, List<String> _) =
        await makeMaterial(minutes: const <int>[15, 15]);
    final String planId = await makePlan(materialId);

    await repos.learning.ensureWeek(_weekStart);
    final LearningSessionData before =
        (await repos.learning.watchDay(_monday).first).single;
    expect(before.status, LearningSessionStatus.planned.code);

    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: before.sectionId,
      day: _monday,
    );

    final List<LearningSessionData> after =
        await repos.learning.watchDay(_monday).first;
    expect(after, hasLength(1), reason: '不得插入第二条同槽位的日程');
    expect(after.single.id, before.id, reason: '就地改那一条，不换行');
    expect(after.single.status, LearningSessionStatus.done.code);
    expect(after.single.completedAt, isNotNull);
  });

  // ---------------------------------------------------------------------------
  // 4. 幂等
  // ---------------------------------------------------------------------------

  test('markSectionDone 幂等：重复调用不新增第二条日程', () async {
    final (String materialId, List<String> sectionIds) =
        await makeMaterial(minutes: const <int>[15, 15]);
    final String planId = await makePlan(materialId);
    final String sectionId = sectionIds.first;

    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionId,
      day: _monday,
    );
    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionId,
      day: _monday,
    );
    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionId,
      day: _monday,
    );

    final List<LearningSessionData> all =
        await (db.select(db.learningSession)).get();
    expect(
      all.where(
        (r) =>
            r.planId == planId &&
            r.day == _monday &&
            r.sectionId == sectionId,
      ),
      hasLength(1),
      reason: '同 (plan_id, day, section_id) 的槽位必须只有一行',
    );
    expect(all, hasLength(1), reason: '整个库也不得多出别的日程');
    expect(all.single.status, LearningSessionStatus.done.code);
  });

  test('markSectionDone 幂等：补出来的那条再打钩也不换行', () async {
    final (String materialId, List<String> sectionIds) =
        await makeMaterial(minutes: const <int>[15]);
    final String planId = await makePlan(materialId);
    final String sectionId = sectionIds.single;

    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionId,
      day: _monday,
    );
    final LearningSessionData first =
        (await repos.learning.watchDay(_monday).first).single;

    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionId,
      day: _monday,
    );
    final LearningSessionData second =
        (await repos.learning.watchDay(_monday).first).single;

    expect(second.id, first.id);
    expect(
      second.completedAt,
      first.completedAt,
      reason: '重复调用不得改写完成时刻',
    );
    expect(await (db.select(db.learningSession)).get(), hasLength(1));
  });

  // ---------------------------------------------------------------------------
  // 5. 没有分节
  // ---------------------------------------------------------------------------

  test('资料没有分节 ⇒ 返回空列表（不是抛错）', () async {
    final String categoryId =
        await repos.learning.upsertCategory(name: '空资料分类');
    final String materialId = await repos.learning.upsertMaterial(
      categoryId: categoryId,
      title: '还没有分节的资料',
    );
    final String planId = await makePlan(materialId);

    expect(await repos.learning.listSectionProgress(planId, materialId), isEmpty);
    expect(
      await repos.learning.watchSectionProgress(planId, materialId).first,
      isEmpty,
    );
  });

  test('未知资料 ⇒ 空列表；未知计划 ⇒ 仍列分节但全是未学（不抛错）', () async {
    final (String materialId, List<String> _) =
        await makeMaterial(minutes: const <int>[15]);
    final String planId = await makePlan(materialId);

    // 未知**资料**：没有分节可列 ⇒ 空列表。
    expect(
      await repos.learning.listSectionProgress(planId, 'lmat-不存在'),
      isEmpty,
    );

    // 未知**计划**：分节是**资料**的（不是计划的），仍列得出来；
    // 只是该计划下一条日程都没有 ⇒ 全部未学。目录因此不会因为计划
    // 尚未建立就整个消失。
    final List<LearningSectionProgress> orphan =
        await repos.learning.listSectionProgress('lplan-不存在', materialId);
    expect(orphan, hasLength(1));
    expect(orphan.single.done, isFalse);
    expect(orphan.single.minutes, 15);
  });

  // ---------------------------------------------------------------------------
  // 6. 只读列表方法不写库
  // ---------------------------------------------------------------------------

  test('只读列表方法不写库：调用前后日程行数与内容逐字不变', () async {
    final (String materialId, List<String> _) =
        await makeMaterial(minutes: const <int>[15, 15]);
    final String planId = await makePlan(materialId);

    await repos.learning.ensureWeek(_weekStart);
    final LearningSessionData planned =
        (await repos.learning.watchDay(_monday).first).single;

    final List<LearningSessionData> sessionsBefore =
        await (db.select(db.learningSession)).get();
    final List<LearningSectionData> sectionsBefore =
        await (db.select(db.learningSection)).get();

    // 让「写库」与「不写库」在毫秒口径上可区分：只读调用若偷偷写了一行，
    // updated_at 至少会往后跳 5ms ⇒ 断言有牙。
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repos.learning.listSectionProgress(planId, materialId);
    await repos.learning.watchSectionProgress(planId, materialId).first;

    final List<LearningSessionData> sessionsAfter =
        await (db.select(db.learningSession)).get();
    final List<LearningSectionData> sectionsAfter =
        await (db.select(db.learningSection)).get();

    expect(sessionsAfter, hasLength(sessionsBefore.length));
    expect(
      sessionsAfter
          .map((r) => '${r.id}|${r.day}|${r.sectionId}|${r.minutes}|'
              '${r.sortOrder}|${r.status}|${r.completedAt}|${r.updatedAt}')
          .toList(),
      sessionsBefore
          .map((r) => '${r.id}|${r.day}|${r.sectionId}|${r.minutes}|'
              '${r.sortOrder}|${r.status}|${r.completedAt}|${r.updatedAt}')
          .toList(),
      reason: '只读列表方法不得写库（日程行逐字不变）',
    );
    expect(
      sectionsAfter.map((r) => '${r.id}|${r.updatedAt}').toList(),
      sectionsBefore.map((r) => '${r.id}|${r.updatedAt}').toList(),
      reason: '只读列表方法不得写库（分节行逐字不变）',
    );
    expect(planned.status, LearningSessionStatus.planned.code);
  });

  // ---------------------------------------------------------------------------
  // 坏样本：参数与引用完整性
  // ---------------------------------------------------------------------------

  test('markSectionDone 坏样本：非法日期 / 未知计划 / 未知分节都抛错且不写库', () async {
    final (String materialId, List<String> sectionIds) =
        await makeMaterial(minutes: const <int>[15]);
    final String planId = await makePlan(materialId);
    final String sectionId = sectionIds.single;

    await expectLater(
      repos.learning.markSectionDone(
        planId: planId,
        sectionId: sectionId,
        day: '2026-02-30',
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.learning.markSectionDone(
        planId: 'lplan-不存在',
        sectionId: sectionId,
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.learning.markSectionDone(
        planId: planId,
        sectionId: 'lsec-不存在',
      ),
      throwsA(isA<ArgumentError>()),
    );

    expect(
      await (db.select(db.learningSession)).get(),
      isEmpty,
      reason: '校验必须发生在写库之前',
    );

    // 好样本对照：同样的调用，参数合法时必须成功。
    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionId,
      day: _monday,
    );
    expect(await (db.select(db.learningSession)).get(), hasLength(1));
  });

  test('markSectionDone 不传 day ⇒ 落到本地日历日（今天）', () async {
    final (String materialId, List<String> sectionIds) =
        await makeMaterial(minutes: const <int>[15]);
    final String planId = await makePlan(materialId);

    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionIds.single,
    );

    final List<LearningSessionData> all =
        await (db.select(db.learningSession)).get();
    expect(all, hasLength(1));
    expect(all.single.day, today(), reason: '缺省 day = 本地日历日');
  });

  test('markSectionDone：分节不属于该计划的资料 ⇒ 抛错', () async {
    final (String materialA, List<String> _) = await makeMaterial(
      title: '资料 A',
      categoryName: '分类 A',
      minutes: const <int>[15],
    );
    final (String materialB, List<String> sectionIdsB) = await makeMaterial(
      title: '资料 B',
      categoryName: '分类 B',
      minutes: const <int>[15],
    );
    final String planId = await makePlan(materialA);

    await expectLater(
      repos.learning.markSectionDone(
        planId: planId,
        sectionId: sectionIdsB.single,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(await (db.select(db.learningSession)).get(), isEmpty);
    expect(materialB, isNot(materialA));
  });

  // ---------------------------------------------------------------------------
  // 订阅流
  // ---------------------------------------------------------------------------

  test('watchSectionProgress：日程变动会推新快照（流是活的）', () async {
    final (String materialId, List<String> sectionIds) =
        await makeMaterial(minutes: const <int>[15, 15]);
    final String planId = await makePlan(materialId);

    final List<List<LearningSectionProgress>> seen =
        <List<LearningSectionProgress>>[];
    final StreamSubscription<List<LearningSectionProgress>> sub =
        repos.learning.watchSectionProgress(planId, materialId).listen(seen.add);
    addTearDown(sub.cancel);

    await pumpEventQueue();
    expect(seen, isNotEmpty, reason: '首帧必须立刻来');
    expect(seen.last.every((p) => !p.done), isTrue);

    await repos.learning.markSectionDone(
      planId: planId,
      sectionId: sectionIds.first,
      day: _monday,
    );
    await pumpEventQueue();

    expect(
      seen.last.firstWhere((p) => p.sectionId == sectionIds.first).done,
      isTrue,
      reason: '写入后流必须推新快照',
    );
  });
}
