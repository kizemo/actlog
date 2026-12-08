// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 学习回填行合并（B46 意见 D-46-e）
// =============================================================================
// 用户原话：「在同一个结束时间段，不要出现相同的学习打卡，要进行合并」。
//
// 口径（B46 裁决 D-46-e）：
//   * 幂等键 `(date, origin_ref)` 仍然**最先**判：同一节重复回填直接
//     `return null`，既有行一个字节都不动（B44 契约不退化）；
//   * 幂等未命中时，再按 `(date, materialId)` + **时段有交集** 找既有学习行：
//     命中 ⇒ **扩窗合并**（`planned_start` 取更早、`planned_end` 取更晚，
//     取并集不缩窗），返回被扩的那一行 id，不新增第二行；
//   * 合并把被并入的分节记进 `result_note`（该行覆盖了哪些节），
//     `origin_ref` 保持原值不动 —— 它是幂等键，改了就等于换了一条记录；
//   * 交集判据 `oldStart <= newEnd && newStart <= oldEnd`：相邻端点
//     （540–570 与 570–600）也算重叠，不引入容差常量。
//   * 合并键里的 `materialId` = `origin_ref` 的**资料段**
//     `learning:<materialId>` **逐字相等**（不是前缀匹配：资料 id 自身
//     含 `:` 时，前缀 `learning:a:` 会命中资料 `a:b` 的行 ⇒ 跨资料误并）。
//
// 判别性：去掉重叠查询（退回「一次一节一行」）⇒ 合并例变红；
// 只扩尾不扩头 ⇒ 双侧扩窗例变红；把合并放到幂等守卫之前 ⇒ 幂等例变红；
// 把交集判据的 `<=` 改成 `<` ⇒ **相邻端点例**变红；
// 把合并键退回前缀匹配 ⇒ **资料 id 含 `:` 例**变红。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart' show PlanStatus;
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:test/test.dart';

const String _device = 'dev-b46-learning-merge';

/// 固定日历日（2026-11-09 是周一）。
const String _day = '2026-11-09';

/// 另一个日历日，用来验「换天各算一条」不受合并影响。
const String _otherDay = '2026-11-10';

const String _materialId = 'lmat-seed-100words';
const String _otherMaterialId = 'lmat-seed-grammar';
const String _title = '100 个常用词';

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

  /// 某天所有未删 `plan_item` 行，按开始时刻升序 —— 直接读真实列值。
  Future<List<QueryRow>> rowsOfDay(String date) {
    return db
        .customSelect(
          'SELECT id, title, status, planned_start, planned_end, '
          'origin_ref, result_note FROM plan_item '
          'WHERE date = ? AND deleted_at IS NULL ORDER BY planned_start, id',
          variables: <Variable<Object>>[Variable<String>(date)],
        )
        .get();
  }

  /// 某天某 `origin_ref` 的行。
  Future<List<QueryRow>> rowsByOrigin(String date, String originRef) {
    return db
        .customSelect(
          'SELECT id, title, status, planned_start, planned_end, '
          'origin_ref, result_note FROM plan_item '
          'WHERE date = ? AND origin_ref = ? AND deleted_at IS NULL',
          variables: <Variable<Object>>[
            Variable<String>(date),
            Variable<String>(originRef),
          ],
        )
        .get();
  }

  Future<String> latestUpsertPayload(String planItemId) async {
    final QueryRow row = await db
        .customSelect(
          "SELECT payload FROM oplog WHERE entity_table = 'plan_item' "
          "AND entity_id = ? AND op = 'upsert' ORDER BY id DESC LIMIT 1",
          variables: <Variable<Object>>[Variable<String>(planItemId)],
        )
        .getSingle();
    return row.read<String>('payload');
  }

  test('时段有交集 ⇒ 合并成一行：扩窗取并集、备注记两节', () async {
    final String? first = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    expect(first, isNotNull);

    // 同一学习内容的下一节，时段与既有行重叠（550–600 ∩ 540–570）。
    final String? second = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-2',
      title: _title,
      plannedStart: 550,
      plannedEnd: 600,
    );

    expect(second, first, reason: '合并返回被扩的那一行，不是新 id');
    final List<QueryRow> rows = await rowsOfDay(_day);
    expect(rows, hasLength(1), reason: '同一结束时间段不许出现两条学习打卡');

    final QueryRow row = rows.single;
    expect(row.read<int?>('planned_start'), 540, reason: '取并集起点，不许缩窗');
    expect(row.read<int?>('planned_end'), 600, reason: '取并集终点');
    expect(row.read<String>('status'), PlanStatus.done.code);
    expect(row.read<String?>('origin_ref'), 'learning:$_materialId:sec-1',
        reason: 'origin_ref 是幂等键，合并时保持原值');
    final String note = row.read<String?>('result_note') ?? '';
    expect(note, contains('sec-1'), reason: '合并后要记下该行覆盖的原有分节');
    expect(note, contains('sec-2'), reason: '被并入的分节必须留痕');
  });

  test('相邻端点算相交：570 处接触的两段合并成一行（540–600）', () async {
    final String? first = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    expect(first, isNotNull);

    // 与上一段**端点相邻**（闭区间在 570 接触）：交集判据 `oldStart <= newEnd
    // && newStart <= oldEnd` 仍然成立 ⇒ 相邻端点按相交处理、合并成一行。
    final String? second = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-2',
      title: _title,
      plannedStart: 570,
      plannedEnd: 600,
    );

    expect(second, first, reason: '相邻端点算相交 ⇒ 合并返回被扩的那一行');
    final List<QueryRow> rows = await rowsOfDay(_day);
    expect(rows, hasLength(1), reason: '相邻端点也不许出现两条学习打卡');

    final QueryRow row = rows.single;
    expect(row.read<int?>('planned_start'), 540, reason: '取并集起点，不许缩窗');
    expect(row.read<int?>('planned_end'), 600, reason: '取并集终点');
    expect(row.read<String?>('origin_ref'), 'learning:$_materialId:sec-1',
        reason: 'origin_ref 是幂等键，合并时保持原值');
  });

  test('合并走 oplog：upsert 的 payload 携带 planned_start', () async {
    final String? first = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-2',
      title: _title,
      plannedStart: 550,
      plannedEnd: 600,
    );

    final String payload = await latestUpsertPayload(first!);
    expect(payload, contains('planned_start'), reason: '合并必须留痕，不许裸 SQL 改行');
    expect(payload, contains('planned_end'));
  });

  test('不重叠 ⇒ 各写一行（负控：合并不能变成无脑吞行）', () async {
    final String? a = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    final String? b = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-2',
      title: _title,
      plannedStart: 600,
      plannedEnd: 630,
    );

    expect(a, isNotNull);
    expect(b, isNotNull);
    expect(b, isNot(a), reason: '时段不相交 ⇒ 两条独立记录');
    expect(await rowsOfDay(_day), hasLength(2));
  });

  test('双侧扩窗：新时段把既有行两端都撑开', () async {
    await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    final String? merged = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-2',
      title: _title,
      plannedStart: 510,
      plannedEnd: 600,
    );

    expect(merged, isNotNull);
    final QueryRow row = (await rowsOfDay(_day)).single;
    expect(row.read<int?>('planned_start'), 510, reason: '新时段更早 ⇒ 起点前移');
    expect(row.read<int?>('planned_end'), 600);
  });

  test('同一节重复回填 ⇒ 返回 null 且既有行时段不变（幂等优先于合并）', () async {
    final String? first = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    expect(first, isNotNull);

    final String? again = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 600,
      plannedEnd: 660,
    );

    expect(again, isNull, reason: 'B44 幂等契约不得因为合并而退化');
    final QueryRow row = (await rowsByOrigin(
      _day,
      'learning:$_materialId:sec-1',
    )).single;
    expect(row.read<int?>('planned_start'), 540);
    expect(row.read<int?>('planned_end'), 570);
    expect(await rowsOfDay(_day), hasLength(1));
  });

  test('不同学习内容即便时段相交也不合并', () async {
    final String? a = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    final String? b = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _otherMaterialId,
      sectionId: 'sec-1',
      title: '语法入门',
      plannedStart: 550,
      plannedEnd: 600,
    );

    expect(a, isNotNull);
    expect(b, isNotNull);
    expect(await rowsOfDay(_day), hasLength(2), reason: '合并键含 materialId');
  });

  test('资料 id 含 `:` 也不跨资料合并（负控：前缀匹配会误并成一行）', () async {
    // 先写资料 `a:b` —— 它的行 `learning:a:b:sec-1` 会被资料 `a` 的**前缀**
    // `learning:a:` 命中 ⇒ 旧实现（按前缀过滤）把两种学习内容并成一行。
    final String? a = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: 'a:b',
      sectionId: 'sec-1',
      title: '资料 a:b',
      plannedStart: 540,
      plannedEnd: 570,
    );
    final String? b = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: 'a',
      sectionId: 'sec-1',
      title: '资料 a',
      plannedStart: 550,
      plannedEnd: 600,
    );

    expect(a, isNotNull);
    expect(b, isNotNull);
    expect(b, isNot(a), reason: '资料 id 含 `:` 时不许跨资料合并');

    final List<QueryRow> rows = await rowsOfDay(_day);
    expect(rows, hasLength(2), reason: '两种学习内容各成一行，互不合并');
    expect(
      rows.map((QueryRow r) => r.read<String?>('origin_ref')).toSet(),
      <String>{'learning:a:b:sec-1', 'learning:a:sec-1'},
      reason: '两行的 origin_ref 各自保持自己的资料段',
    );
  });

  test('换天不受影响：同节同时段在不同日历日各一行', () async {
    final String? a = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    final String? b = await repos.planItem.createLearningBackfill(
      date: _otherDay,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );

    expect(a, isNotNull);
    expect(b, isNotNull);
    expect(await rowsOfDay(_day), hasLength(1));
    expect(await rowsOfDay(_otherDay), hasLength(1));
  });
}