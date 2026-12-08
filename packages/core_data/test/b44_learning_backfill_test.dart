// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 学习回填行（B44 意见 4 / A2）
// =============================================================================
// 口径（B44 裁决 C11 / C12）：
//   * 回填行 `title` = 学习内容标题，**不追加「回填」字样**；
//   * 直接落成 `done`（写 `done_at`），`origin_ref = 'learning:<materialId>:<sectionId>'`；
//   * `source_type` 只能取既有值域里的 `manual`（CHECK 在 v1 冻结）；
//   * 幂等键 = `(date, origin_ref)`：重复调用不写第二条、不改既有行；
//     换节 / 换天各算一条；
//   * `planned_end <= planned_start` ⇒ 向后顺延 1 分钟（零长度时段会被网格丢弃）。
//
// 判别性：去掉去重查询、把 origin_ref 拼错、或把 status 写回 planned，
// 都会让至少一条变红。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart' show PlanStatus;
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:test/test.dart';

const String _device = 'dev-b44-learning-backfill';

/// 固定日历日（2026-11-09 是周一）。
const String _day = '2026-11-09';

/// 另一个日历日，用来验「换天各算一条」。
const String _otherDay = '2026-11-10';

const String _materialId = 'lmat-seed-100words';
const String _sectionId = 'sec-1';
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

  Future<List<QueryRow>> rowsByOrigin(String date, String originRef) {
    return db
        .customSelect(
          'SELECT id, date, title, detail, status, done_at, source_type, '
          'is_habit_ref, planned_start, planned_end, origin_ref '
          'FROM plan_item WHERE date = ? AND origin_ref = ? AND deleted_at IS NULL',
          variables: <Variable<Object>>[
            Variable<String>(date),
            Variable<String>(originRef),
          ],
        )
        .get();
  }

  Future<int> countAll() async {
    final QueryRow row = await db
        .customSelect('SELECT COUNT(*) AS n FROM plan_item')
        .getSingle();
    return row.read<int>('n');
  }

  test('回填行：标题即学习标题、done、来源标注、时段落库', () async {
    final String? id = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );

    expect(id, isNotNull, reason: '首次调用必须真的写一行');

    final List<QueryRow> rows = await rowsByOrigin(
      _day,
      'learning:$_materialId:$_sectionId',
    );
    expect(rows, hasLength(1));
    final QueryRow row = rows.single;
    expect(row.read<String>('id'), id);
    expect(row.read<String>('title'), _title, reason: '不得追加「回填」字样');
    expect(row.read<String>('detail'), '');
    expect(row.read<String>('status'), PlanStatus.done.code);
    expect(row.read<String?>('done_at'), isNotNull, reason: 'done 必须带完成时刻');
    expect(row.read<String>('source_type'), 'manual', reason: 'CHECK 值域里只有 manual 可用');
    expect(row.read<int>('is_habit_ref'), 0);
    expect(row.read<int>('planned_start'), 540);
    expect(row.read<int>('planned_end'), 570);
  });

  test('幂等：同一天同一节重复调用不写第二条、也不改既有行', () async {
    final String? first = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );
    expect(first, isNotNull);

    // 用户手动改过标题后，再触发一次回填：既有行必须原样保留。
    await repos.planItem.setTitle(first!, '用户改过的标题');

    final String? second = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
      plannedStart: 600,
      plannedEnd: 660,
    );

    expect(second, isNull, reason: '重复回填不返回新 id');
    expect(await countAll(), 1, reason: '同一 (date, origin_ref) 只许一行');
    final QueryRow row = (await rowsByOrigin(
      _day,
      'learning:$_materialId:$_sectionId',
    )).single;
    expect(row.read<String>('title'), '用户改过的标题');
    expect(row.read<int>('planned_start'), 540, reason: '既有行时段不许被覆盖');
  });

  test('换节 / 换天：各算一条', () async {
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
    final String? c = await repos.planItem.createLearningBackfill(
      date: _otherDay,
      materialId: _materialId,
      sectionId: 'sec-1',
      title: _title,
      plannedStart: 540,
      plannedEnd: 570,
    );

    expect(<String?>[a, b, c], everyElement(isNotNull));
    expect(await countAll(), 3);
  });

  test('零长度时段：结束顺延 1 分钟，避免被网格整条丢弃', () async {
    final String? id = await repos.planItem.createLearningBackfill(
      date: _day,
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
      plannedStart: 720,
      plannedEnd: 720,
    );
    expect(id, isNotNull);
    final QueryRow row = (await rowsByOrigin(
      _day,
      'learning:$_materialId:$_sectionId',
    )).single;
    expect(row.read<int>('planned_start'), 720);
    expect(row.read<int>('planned_end'), 721);
  });

  test('空标题 / 空 id / 越界分钟数一律抛 ArgumentError', () async {
    await expectLater(
      repos.planItem.createLearningBackfill(
        date: _day,
        materialId: _materialId,
        sectionId: _sectionId,
        title: '   ',
        plannedStart: 540,
        plannedEnd: 570,
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.planItem.createLearningBackfill(
        date: _day,
        materialId: '  ',
        sectionId: _sectionId,
        title: _title,
        plannedStart: 540,
        plannedEnd: 570,
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.planItem.createLearningBackfill(
        date: _day,
        materialId: _materialId,
        sectionId: _sectionId,
        title: _title,
        plannedStart: 1440,
        plannedEnd: 1500,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(await countAll(), 0, reason: '校验失败不得留下半条行');
  });
}