// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · ReminderRepository（B79 · W1 数据层）
// =============================================================================
// 判据：
//   · upsert 新建：一行、rev=1、两通道按入参、oplog 一条 upsert；
//   · upsert 既有：同一 ID、rev+1、remind_at 与通道更新，行数不变；
//   · 两通道都关：已有行落墓碑（deleted_at 非空 + rev+1 + oplog delete），
//     没有既有行则不写任何东西；
//   · dueAt：闭区间（remind_at == at 命中、at-1 不命中），且排除墓碑 /
//     enabled=0 / 两通道皆关 / 已触发过（last_fired_at 非空）；
//   · markFired：last_fired_at 与 updated_at 落 firedAt、rev+1、留 oplog。
// =============================================================================

import 'package:core_data/core_data.dart';
// `core_db` 也导出同名 `Reminder`（drift 表类）；这里要的是 `core_domain` 的实体。
import 'package:core_db/core_db.dart' hide Reminder, Todo;
import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart'
    show BooleanExpressionOperators, Value, Variable;
import 'package:test/test.dart';

const String _device = 'dev-b79-w1';
const int _at = 1800000000000;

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

  Future<ReminderData> rowOf(String id) {
    return (db.select(db.reminder)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<List<Map<String, Object?>>> oplogOf(String entityId) async {
    final rows = await db
        .customSelect(
          'SELECT op, payload FROM oplog WHERE entity_table = ? '
          'AND entity_id = ? ORDER BY id',
          variables: <Variable<String>>[
            const Variable<String>('reminder'),
            Variable<String>(entityId),
          ],
        )
        .get();
    return rows.map((r) => r.data).toList(growable: false);
  }

  /// 直接插一行提醒（fixture，不落 oplog），用于钉边界判据。
  Future<String> seedReminder({
    required String id,
    String targetId = 'pi-seed',
    int remindAt = _at,
    int enabled = 1,
    int notifyPc = 1,
    int notifyMobile = 0,
    int? deletedAt,
  }) async {
    await db.into(db.reminder).insert(
          ReminderCompanion.insert(
            id: id,
            targetType: ReminderTargetType.planItem.code,
            targetId: targetId,
            remindAt: remindAt,
            createdAt: 1000,
            updatedAt: 1000,
            originDeviceId: _device,
            enabled: Value(enabled),
            notifyPc: Value(notifyPc),
            notifyMobile: Value(notifyMobile),
            deletedAt: Value(deletedAt),
            rev: const Value(2),
          ),
        );
    return id;
  }

  test('upsert 新建：一行、rev=1、两通道按入参、oplog 一条 upsert', () async {
    final Reminder? reminder = await repos.reminder.upsertForPlanItem(
      planItemId: 'pi-1',
      remindAt: _at,
      notifyPc: true,
      notifyMobile: true,
    );

    expect(reminder, isNotNull);
    expect(reminder!.targetType, ReminderTargetType.planItem);
    expect(reminder.targetId, 'pi-1');
    expect(reminder.remindAt, _at);
    expect(reminder.repeatRule, RepeatRule.none);
    expect(reminder.enabled, isTrue);
    expect(reminder.notifyPc, isTrue);
    expect(reminder.notifyMobile, isTrue);
    expect(reminder.rev, 1);

    final ReminderData row = await rowOf(reminder.id);
    expect(row.deletedAt, isNull);
    expect(row.enabled, 1);
    expect(row.notifyPc, 1);
    expect(row.notifyMobile, 1);

    final ops = await oplogOf(reminder.id);
    expect(ops, hasLength(1));
    expect(ops.single['op'], 'upsert');
    final String payload = ops.single['payload']! as String;
    expect(payload, contains('"notify_pc":1'));
    expect(payload, contains('"notify_mobile":1'));
    expect(payload, contains('"rev":1'));
  });

  test('upsert 既有：同一 ID、rev+1、remind_at 与通道更新，行数不变', () async {
    final Reminder? first = await repos.reminder.upsertForPlanItem(
      planItemId: 'pi-2',
      remindAt: _at,
      notifyPc: true,
      notifyMobile: false,
    );
    final Reminder? second = await repos.reminder.upsertForPlanItem(
      planItemId: 'pi-2',
      remindAt: _at + 60000,
      notifyPc: false,
      notifyMobile: true,
    );

    expect(second, isNotNull);
    expect(second!.id, first!.id);
    expect(second.rev, 2);
    expect(second.remindAt, _at + 60000);
    expect(second.notifyPc, isFalse);
    expect(second.notifyMobile, isTrue);

    final rows = await (db.select(db.reminder)
          ..where((t) => t.targetId.equals('pi-2') & t.deletedAt.isNull()))
        .get();
    expect(rows, hasLength(1), reason: 'upsert 不应给同一计划条目建第二行');

    final ops = await oplogOf(first.id);
    expect(ops, hasLength(2));
    expect(ops.map((o) => o['op']), everyElement('upsert'));
    expect(ops.last['payload'], contains('"rev":2'));
  });

  test('两通道都关：已有行落墓碑（deleted_at 非空 + rev+1 + oplog delete）', () async {
    final Reminder? created = await repos.reminder.upsertForPlanItem(
      planItemId: 'pi-3',
      remindAt: _at,
      notifyPc: true,
      notifyMobile: true,
    );

    final Reminder? removed = await repos.reminder.upsertForPlanItem(
      planItemId: 'pi-3',
      remindAt: _at,
      notifyPc: false,
      notifyMobile: false,
    );

    expect(removed, isNull);
    final ReminderData row = await rowOf(created!.id);
    expect(row.deletedAt, isNotNull);
    expect(row.rev, 2);
    expect(
      await repos.reminder
          .listForTarget(ReminderTargetType.planItem, 'pi-3'),
      isEmpty,
    );

    final ops = await oplogOf(created.id);
    expect(ops, hasLength(2));
    expect(ops.last['op'], 'delete');
    expect(ops.last['payload'], contains('"deleted_at"'));
  });

  test('两通道都关且没有既有行：返回 null，不写行也不写 oplog', () async {
    final Reminder? result = await repos.reminder.upsertForPlanItem(
      planItemId: 'pi-4',
      remindAt: _at,
      notifyPc: false,
      notifyMobile: false,
    );

    expect(result, isNull);
    final rows = await (db.select(db.reminder)
          ..where((t) => t.targetId.equals('pi-4')))
        .get();
    expect(rows, isEmpty);
    final count = await db
        .customSelect(
          "SELECT COUNT(*) AS c FROM oplog WHERE entity_table = 'reminder'",
        )
        .getSingle();
    expect(count.data['c'], 0);
  });

  test('dueAt：闭区间 + 排除墓碑 / enabled=0 / 两通道皆关', () async {
    await seedReminder(id: 'rm-hit-pc', notifyPc: 1, notifyMobile: 0);
    await seedReminder(id: 'rm-hit-mobile', notifyPc: 0, notifyMobile: 1);
    await seedReminder(id: 'rm-future', remindAt: _at + 1);
    await seedReminder(id: 'rm-disabled', enabled: 0);
    await seedReminder(id: 'rm-both-off', notifyPc: 0, notifyMobile: 0);
    await seedReminder(id: 'rm-deleted', deletedAt: 9999);

    final List<Reminder> due = await repos.reminder.dueAt(_at);
    expect(
      due.map((r) => r.id).toList(),
      <String>['rm-hit-mobile', 'rm-hit-pc'],
    );

    expect(
      await repos.reminder.dueAt(_at - 1),
      isEmpty,
      reason: 'at - 1 时所有提醒都还没到点',
    );
  });

  test('dueAt：未触发过才命中，markFired 之后退出 due 集合', () async {
    await seedReminder(id: 'rm-fresh');

    expect(
      (await repos.reminder.dueAt(_at)).map((r) => r.id).toList(),
      <String>['rm-fresh'],
      reason: '首次查询：已到点、通道开着、last_fired_at 为空',
    );

    await repos.reminder.markFired('rm-fresh', _at);

    expect(
      await repos.reminder.dueAt(_at),
      isEmpty,
      reason: 'markFired 落 last_fired_at 后不应再命中（重启后不重弹、不重复写 rev）',
    );
  });

  test('markFired：last_fired_at 与 updated_at 落 firedAt，rev+1，留 oplog', () async {
    final Reminder? created = await repos.reminder.upsertForPlanItem(
      planItemId: 'pi-6',
      remindAt: _at,
      notifyPc: true,
      notifyMobile: true,
    );
    await repos.reminder.markFired(created!.id, _at + 5);

    final ReminderData row = await rowOf(created.id);
    expect(row.lastFiredAt, _at + 5);
    expect(row.updatedAt, _at + 5);
    expect(row.rev, 2);

    final ops = await oplogOf(created.id);
    expect(ops, hasLength(2));
    expect(ops.last['op'], 'upsert');
    expect(ops.last['payload'], contains('"last_fired_at":${_at + 5}'));
  });

  test('markFired：未知提醒抛 StateError 且不写 oplog', () async {
    await expectLater(
      repos.reminder.markFired('rm-missing', _at),
      throwsA(isA<StateError>()),
    );
    final count = await db
        .customSelect(
          "SELECT COUNT(*) AS c FROM oplog WHERE entity_table = 'reminder'",
        )
        .getSingle();
    expect(count.data['c'], 0);
  });

  test('listForTarget：按目标过滤、排除墓碑、按触发时刻升序', () async {
    await seedReminder(id: 'rm-late', targetId: 'pi-7', remindAt: _at + 10);
    await seedReminder(id: 'rm-early', targetId: 'pi-7', remindAt: _at);
    await seedReminder(id: 'rm-other', targetId: 'pi-other', remindAt: _at);
    await seedReminder(id: 'rm-tomb', targetId: 'pi-7', deletedAt: 5);

    final List<Reminder> list = await repos.reminder
        .listForTarget(ReminderTargetType.planItem, 'pi-7');
    expect(list.map((r) => r.id).toList(), <String>['rm-early', 'rm-late']);
  });
}