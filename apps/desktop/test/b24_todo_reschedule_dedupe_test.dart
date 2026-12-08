// apps/desktop/test/b24_todo_reschedule_dedupe_test.dart
//
// B24 · W1 数据层：改期**不得**新增第二条 open 待办（契约
// docs\b24-projects-timeline-plan.md §2 D7）。
//
// 判重键 = `project_id` + `title` + `status='open'` + 未删除，**不含 `due_date`**。
// 旧实现的键里塞了旧的 `due_date`，于是「待办被单独勾完成」或「日期被别处改过」
// 时命中不到 ⇒ 再 INSERT 一条 ⇒ 同一条任务在右栏出现两条。真机活库
// `D:\Program Files\fluxlog\userdata\fluxlog.db` 的项目 `filemanager开发` 里
// 里程碑 `第一部分` 就是 `done 2026-12-12` + `open 2026-11-28` 两条。
//
// 本文件钉六条：
//   T1：真机那条缺陷形态（done 12-12 + open 11-28）再改期 ⇒ open 收敛为 1 条，
//       done 历史行不动 —— 旧实现在这里会插出第 2 条 open；
//   T2：既有 open 行的 `due_date` 被别处改过（漂移）⇒ 仍命中同一条，总行数不涨 ——
//       这是判别旧键最直接的一条；
//   T3：历史同键多条 open ⇒ 改期时就地收敛为 1 条，其余**软删**（不物理删）；
//   T4：连改三次目标日 ⇒ 每次都只有 1 条，`due_date` 跟着走，行数恒为 1；
//   T5：取消排期（`targetDate: null`）⇒ 1 行、`due_date` 清空、状态仍 open；
//   T6：只剩 done 行时取消排期 ⇒ 不新建 open、不把 done 行改活。
//
// 判据全是库里的真实行，不看 UI。
import 'package:fluxlog/src/data/project_store.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart' show TodoStatus;
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FluxLogDatabase db;
  late FluxLogRepositories repos;
  late ProjectStore store;

  setUp(() {
    db = openInMemoryFluxLogDatabase();
    repos = FluxLogRepositories(db, deviceId: 'b24-reschedule-dedupe-test');
    store = ProjectStore(repos);
  });

  tearDown(() async {
    await db.close();
  });

  /// `todo` 表的全部行（含 `done`、含已软删的墓碑）。
  Future<List<TodoData>> allTodoRows() => db.select(db.todo).get();

  /// 「同项目 + 同标题 + open + 未删」的行 —— 正是 B24 · D7 的判重键。
  Future<List<TodoData>> openRowsOf(String projectId, String title) async {
    final List<TodoData> rows = await allTodoRows();
    return rows
        .where((TodoData row) =>
            row.projectId == projectId &&
            row.title == title &&
            row.status == TodoStatus.open.code &&
            row.deletedAt == null)
        .toList(growable: false);
  }

  /// 直接写库把某条待办改成 `done`（模拟它早先被单独勾过完成）。
  Future<void> markDoneDirectly(String id, String dueDate) async {
    await (db.update(db.todo)..where((t) => t.id.equals(id))).write(
      TodoCompanion(
        dueDate: Value<String>(dueDate),
        status: Value<String>(TodoStatus.done.code),
        completedAt: Value<int?>(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  /// 直接插一条 open 待办（模拟旧实现当年留下的重复行）。
  Future<void> insertOpenDirectly({
    required String id,
    required String projectId,
    required String title,
    required String dueDate,
    required int createdAt,
  }) async {
    await db.into(db.todo).insert(
          TodoCompanion.insert(
            id: id,
            title: title,
            dueDate: Value<String>(dueDate),
            projectId: Value<String>(projectId),
            status: Value<String>(TodoStatus.open.code),
            createdAt: createdAt,
            updatedAt: createdAt,
            originDeviceId: 'b24-seed',
          ),
        );
  }

  test('T1：真机缺陷形态（done 12-12 + open 11-28）再改期 ⇒ 只剩 1 条 open',
      () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '第一部分',
      targetDate: '2026-11-28',
    );

    // 复刻真机活库的现状：一条 done 12-12（被单独勾完成后日期又被改过）、
    // 一条 open 11-28（旧实现留下的那条）。两者同项目同标题。
    final TodoData origin = (await allTodoRows()).single;
    final int now = DateTime.now().millisecondsSinceEpoch;
    await markDoneDirectly(origin.id, '2026-12-12');
    const String legacyOpenId = 'b24-legacy-open-1';
    await insertOpenDirectly(
      id: legacyOpenId,
      projectId: projectId,
      title: '第一部分',
      dueDate: '2026-11-28',
      createdAt: now - 1000,
    );
    expect(
      (await openRowsOf(projectId, '第一部分')).length,
      1,
      reason: '前置：改期前 open 恰好 1 条（另一条是 done）',
    );

    await store.setMilestoneTargetDate(
      milestoneId: milestoneId,
      targetDate: '2026-12-12',
    );

    final List<TodoData> open = await openRowsOf(projectId, '第一部分');
    expect(open.length, 1, reason: 'B24 D7：改期后同键 open 只能有 1 条');
    expect(
      open.single.id,
      legacyOpenId,
      reason: '命中的是既有那条 open 行，不是新 INSERT 的一条',
    );
    expect(open.single.dueDate, '2026-12-12', reason: '就地改期');

    final List<TodoData> all = await allTodoRows();
    expect(all.length, 2, reason: '旧实现在这里会插出第 3 行（第 2 条 open）');
    final TodoData done =
        all.firstWhere((TodoData row) => row.status == TodoStatus.done.code);
    expect(done.id, origin.id);
    expect(done.dueDate, '2026-12-12', reason: 'done 历史行一律不动');
    expect((await repos.todo.listOpen()).length, 1, reason: '右栏只该看见 1 条');
  });

  test('T2：既有 open 行的 due_date 被别处改过 ⇒ 仍命中同一条，行数不涨',
      () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '第二部分',
      targetDate: '2026-11-28',
    );

    final TodoData origin = (await allTodoRows()).single;
    // 模拟漂移：这条待办的日期在别处被改成了 11-05（判重键若含 due_date，
    // 接下来按 12-12 就再也找不到它）。
    await (db.update(db.todo)..where((t) => t.id.equals(origin.id))).write(
          TodoCompanion(dueDate: Value<String>('2026-11-05')),
        );

    await store.setMilestoneTargetDate(
      milestoneId: milestoneId,
      targetDate: '2026-12-12',
    );

    final List<TodoData> all = await allTodoRows();
    expect(
      all.length,
      1,
      reason: '判别性：旧实现把旧 due_date 当键，这里会插出第 2 条 open',
    );
    expect(all.single.id, origin.id, reason: '还是原来那条，被就地改写');
    expect(all.single.dueDate, '2026-12-12');
    expect(all.single.status, TodoStatus.open.code);
    expect((await repos.todo.listOpen()).length, 1);
  });

  test('T3：历史同键多条 open ⇒ 改期时就地收敛为 1 条，其余软删不物理删',
      () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '第三部分',
      targetDate: '2026-11-28',
    );

    final TodoData keeper = (await allTodoRows()).single;
    const String dupId = 'b24-dup-open-1';
    await insertOpenDirectly(
      id: dupId,
      projectId: projectId,
      title: '第三部分',
      dueDate: '2026-11-29',
      createdAt: DateTime.now().millisecondsSinceEpoch + 5000,
    );
    expect(
      (await openRowsOf(projectId, '第三部分')).length,
      2,
      reason: '前置：先造出同键 2 条 open',
    );

    await store.setMilestoneRange(
      milestoneId: milestoneId,
      startDate: null,
      targetDate: '2026-12-12',
    );

    final List<TodoData> open = await openRowsOf(projectId, '第三部分');
    expect(open.length, 1, reason: '同键 open 必须收敛为 1 条');
    expect(open.single.id, keeper.id, reason: '保留最早创建的那条');
    expect(open.single.dueDate, '2026-12-12');

    final List<TodoData> all = await allTodoRows();
    expect(all.length, 2, reason: '软删（deleted_at 墓碑）而不是物理删');
    expect(
      all.where((TodoData row) => row.deletedAt != null).length,
      1,
      reason: '多余那条写成墓碑，同步侧看得见',
    );
    expect(
      all.firstWhere((TodoData row) => row.id == dupId).deletedAt,
      isNotNull,
    );
    expect((await repos.todo.listOpen()).length, 1);
  });

  test('T4：连改三次目标日 ⇒ 每次只有 1 条，due_date 跟着走，行数恒为 1', () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '第四部分',
      targetDate: '2026-11-28',
    );

    for (final String date in <String>[
      '2026-12-01',
      '2026-12-05',
      '2026-12-09',
    ]) {
      await store.setMilestoneTargetDate(
        milestoneId: milestoneId,
        targetDate: date,
      );
      final List<TodoData> all = await allTodoRows();
      expect(all.length, 1, reason: '改成 $date 这轮不许新增行');
      expect(all.single.dueDate, date, reason: '改成 $date 这轮 due_date 要跟着走');
      expect(all.single.status, TodoStatus.open.code);
    }
    expect((await repos.todo.listOpen()).length, 1);
  });

  test('T5：取消排期（targetDate: null）⇒ 1 行、due_date 清空、仍 open', () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '第五部分',
      targetDate: '2026-11-28',
    );
    expect((await allTodoRows()).length, 1);

    await store.setMilestoneTargetDate(
      milestoneId: milestoneId,
      targetDate: null,
    );

    final List<TodoData> all = await allTodoRows();
    expect(all.length, 1, reason: '取消排期不新建、也不删那条待办');
    expect(all.single.dueDate, isNull, reason: '只是没有截止日了');
    expect(all.single.status, TodoStatus.open.code, reason: '事情还在，仍是 open');
    expect(all.single.projectId, projectId);
  });

  test('T6：只剩 done 行时取消排期 ⇒ 不新建 open、不把 done 改活', () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '第六部分',
      targetDate: '2026-11-28',
    );

    // 走生产通道勾完成：那条待办变 done。
    await store.setMilestoneAchieved(milestoneId: milestoneId, achieved: true);
    expect(await repos.todo.listOpen(), isEmpty, reason: '前置：open 已清空');

    await store.setMilestoneTargetDate(
      milestoneId: milestoneId,
      targetDate: null,
    );

    final List<TodoData> all = await allTodoRows();
    expect(all.length, 1, reason: '取消排期不许凭空造一条待办');
    expect(
      all.single.status,
      TodoStatus.done.code,
      reason: 'B24 D7：done 历史行不动，也不参与判重',
    );
    expect(await repos.todo.listOpen(), isEmpty);
  });
}