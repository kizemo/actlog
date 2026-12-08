// apps/desktop/test/b45_learning_backfill_minutes_test.dart
//
// B45 · D-45-a 判别性测试：学习回填的时长至少要有一节课（15 分钟）。
//
// 用户原话：「回填学习记录，起始时长应为 15 分钟（1 节 15 分钟）」。
// 旧口径是「实际停留多久就写多久」⇒ 停留 60 秒只得到 1–2 分钟的时段，时间轴上
// 看不出「我学过这一节」。新口径：15 分钟是**下限**，不是固定值。
//
// 判据：
//   1. 停留 2 分钟 ⇒ 15 分钟（下限生效）；
//   2. 真的学了 25 分钟 ⇒ 保留 25 分钟（不压缩真实投入）；
//   3. 调用方没给标称时长（null）⇒ 退回默认下限 15；
//   4. 越过 23:59 收敛到 1439（不让端到端越界）；
//   5. 传入的起点晚于当前时刻 ⇒ 用当前时刻作起点，仍然满足下限。
//
// 判别性：把 `minSpan` 换回 0（旧实现口径）⇒ 用例 1 / 3 / 5 红；
// 把下限写成「固定 15」（`actual` 直接丢弃）⇒ 用例 2 红。
import 'package:fluxlog/src/data/learning_store.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _today = '2026-11-09';
const String _materialId = 'lmat-b45-backfill-minutes';
const String _sectionId = 'sec-b45-1';
const String _title = '用日志帮助精进 —— FluxLog必读';

final class _Harness {
  _Harness._(this.db, this.container);

  final FluxLogDatabase db;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b45-backfill-minutes-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(db, container);
  }

  LearningBackfillWriter get writer =>
      container.read(learningBackfillWriterProvider);

  /// 读回落库那一段（真库直查，绕过任何 provider 缓存）。
  Future<QueryRow?> row() {
    return db
        .customSelect(
          'SELECT planned_start, planned_end FROM plan_item '
          'WHERE date = ? AND origin_ref = ?',
          variables: <Variable<Object>>[
            const Variable<String>(_today),
            const Variable<String>('learning:$_materialId:$_sectionId'),
          ],
        )
        .getSingleOrNull();
  }
}

void main() {
  test('停留 2 分钟 ⇒ 至少 15 分钟', () async {
    final _Harness harness = _Harness.create();
    await harness.writer.write(
      startedAt: DateTime(2026, 11, 9, 9),
      at: DateTime(2026, 11, 9, 9, 2),
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
      sectionMinutes: 15,
    );

    final QueryRow? row = await harness.row();
    expect(row, isNotNull, reason: '有停留就必须落一行');
    expect(row!.read<int>('planned_start'), 540);
    expect(
      row.read<int>('planned_end'),
      555,
      reason: '停留 2 分钟只记 2 分钟 ⇒ 时间轴上仍看不出「学过这一节」',
    );
  });

  test('真实投入 25 分钟 ⇒ 保留 25 分钟，不被下限压回 15', () async {
    final _Harness harness = _Harness.create();
    await harness.writer.write(
      startedAt: DateTime(2026, 11, 9, 9),
      at: DateTime(2026, 11, 9, 9, 25),
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
      sectionMinutes: 15,
    );

    final QueryRow? row = await harness.row();
    expect(row!.read<int>('planned_start'), 540);
    expect(row.read<int>('planned_end'), 565, reason: '下限不得压缩真实投入的时间');
  });

  test('调用方没给标称时长 ⇒ 退回默认下限 15 分钟', () async {
    final _Harness harness = _Harness.create();
    await harness.writer.write(
      startedAt: DateTime(2026, 11, 9, 9),
      at: DateTime(2026, 11, 9, 9, 1),
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
    );

    final QueryRow? row = await harness.row();
    expect(row!.read<int>('planned_start'), 540);
    expect(row.read<int>('planned_end'), 540 + learningBackfillDefaultMinutes);
    expect(learningBackfillDefaultMinutes, 15);
  });

  test('越过 23:59 ⇒ 收敛到 1439', () async {
    final _Harness harness = _Harness.create();
    await harness.writer.write(
      startedAt: DateTime(2026, 11, 9, 23, 50),
      at: DateTime(2026, 11, 9, 23, 52),
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
      sectionMinutes: 15,
    );

    final QueryRow? row = await harness.row();
    expect(row!.read<int>('planned_start'), 1430);
    expect(row.read<int>('planned_end'), 1439, reason: '当日分钟数上限是 1439');
  });

  test('起点晚于当前时刻 ⇒ 以当前时刻为起点，仍满足下限', () async {
    final _Harness harness = _Harness.create();
    await harness.writer.write(
      startedAt: DateTime(2026, 11, 9, 9, 10),
      at: DateTime(2026, 11, 9, 9),
      materialId: _materialId,
      sectionId: _sectionId,
      title: _title,
      sectionMinutes: 15,
    );

    final QueryRow? row = await harness.row();
    expect(row!.read<int>('planned_start'), 540, reason: '起点不得晚于终点');
    expect(row.read<int>('planned_end'), 555);
  });

  test('标题为空 ⇒ 不落库（既有守卫不变）', () async {
    final _Harness harness = _Harness.create();
    final String? id = await harness.writer.write(
      startedAt: DateTime(2026, 11, 9, 9),
      at: DateTime(2026, 11, 9, 9, 2),
      materialId: _materialId,
      sectionId: _sectionId,
      title: '   ',
      sectionMinutes: 15,
    );

    expect(id, isNull);
    expect(await harness.row(), isNull);
  });
}