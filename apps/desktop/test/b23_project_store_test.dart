// apps/desktop/test/b23_project_store_test.dart
//
// B23 · W1 数据层：项目任务进待办池的日期语义 + 「完成」通道。
//
// 本文件钉六条（契约 docs\b23-projects-timeline-plan.md §2 D3.2 / D7）：
//   T1：`due_date` 开始日优先 ⇒ 有 `start_date` 时用开始日，不是结束日；
//   T2：没有 `start_date` 的历史行仍取 `target_date`（不回归）；
//   T3：改目标日**不重复插**待办，且已有 `start_date` 时 `due_date` 不动；
//   T4：改区间把开始日前移 ⇒ 同一条待办跟着走；老数据（只有 `target_date`
//       建的待办）加 `start_date` 时也必须命中同一条，不许新增；
//   T5：勾完成 ⇒ `achieved_at` 写毫秒 + 对应待办 `done` + `completed_at` 写值；
//       取消勾 ⇒ `achieved_at` 置空 + 对应待办回 `open` + `completed_at` 清空；
//   T6：定位不到对应待办 ⇒ 只写 `achieved_at`，不报错、**不新建**待办行。
//
// 判据全是库里的真实行，不看 UI。
import 'package:fluxlog/src/data/project_store.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart' show Todo, TodoStatus;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FluxLogDatabase db;
  late FluxLogRepositories repos;
  late ProjectStore store;

  setUp(() {
    db = openInMemoryFluxLogDatabase();
    repos = FluxLogRepositories(db, deviceId: 'b23-project-store-test');
    store = ProjectStore(repos);
  });

  tearDown(() async {
    await db.close();
  });

  /// 读出 `todo` 表的全部行（含 `done`，`repos.todo.listOpen()` 只看得到 open）。
  Future<List<TodoData>> allTodoRows() => db.select(db.todo).get();

  test('T1：有开始日 ⇒ 待办 due_date 取开始日（不是结束日）', () async {
    final String projectId = await store.createProject(name: '甲');
    await store.createMilestone(
      projectId: projectId,
      title: '写文档',
      startDate: '2026-11-05',
      targetDate: '2026-11-09',
    );

    final List<Todo> todos = await repos.todo.listOpen();
    expect(todos.length, 1, reason: '排了期就该在待办池里看见');
    expect(
      todos.single.dueDate,
      '2026-11-05',
      reason: 'D3.2：due_date = start_date ?? target_date',
    );
    expect(todos.single.projectId, projectId);
  });

  test('T2：没有开始日 ⇒ due_date 回落目标日', () async {
    final String projectId = await store.createProject(name: '甲');
    await store.createMilestone(
      projectId: projectId,
      title: '写文档',
      targetDate: '2026-11-09',
    );

    final List<Todo> todos = await repos.todo.listOpen();
    expect(todos.length, 1);
    expect(todos.single.dueDate, '2026-11-09');
  });

  test('T3：有开始日的任务改目标日 ⇒ 不新增待办，due_date 不动', () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '写文档',
      startDate: '2026-11-05',
      targetDate: '2026-11-09',
    );

    await store.setMilestoneTargetDate(
      milestoneId: milestoneId,
      targetDate: '2026-11-12',
    );
    await store.setMilestoneTargetDate(
      milestoneId: milestoneId,
      targetDate: '2026-11-20',
    );

    final List<Todo> todos = await repos.todo.listOpen();
    expect(todos.length, 1, reason: '改期绝不能重复插待办');
    expect(
      todos.single.dueDate,
      '2026-11-05',
      reason: '开始日优先 ⇒ 只改目标日不该移动待办日期',
    );
  });

  test('T4：改区间 ⇒ 同一条待办跟着开始日走（老数据也不新增）', () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '写文档',
      startDate: '2026-11-05',
      targetDate: '2026-11-09',
    );

    await store.setMilestoneRange(
      milestoneId: milestoneId,
      startDate: '2026-11-03',
      targetDate: '2026-11-09',
    );

    List<Todo> todos = await repos.todo.listOpen();
    expect(todos.length, 1, reason: '改开始日也必须是同一条待办');
    expect(todos.single.dueDate, '2026-11-03');

    // 老数据兼容：早期版本按 target_date 建的待办（没有 start_date 的键），
    // 现在给这条任务补上开始日 ⇒ 必须回落旧键命中同一条，而不是新增一条。
    final String legacyId = await store.createMilestone(
      projectId: projectId,
      title: '老任务',
      targetDate: '2026-12-01',
    );
    expect((await allTodoRows()).length, 2, reason: '老任务只排了目标日');

    await store.setMilestoneRange(
      milestoneId: legacyId,
      startDate: '2026-11-28',
      targetDate: '2026-12-01',
    );

    final List<TodoData> rows = await allTodoRows();
    final List<TodoData> legacyRows = rows
        .where((TodoData row) => row.title == '老任务' && row.deletedAt == null)
        .toList(growable: false);
    expect(legacyRows.length, 1, reason: '补开始日绝不能多出一条待办');
    expect(legacyRows.single.dueDate, '2026-11-28');

    todos = await repos.todo.listOpen();
    expect(todos.length, 2);
  });

  test('T5：勾完成 / 取消勾 ⇒ achieved_at 与待办状态一起走', () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '写文档',
      startDate: '2026-11-05',
      targetDate: '2026-11-09',
    );

    await store.setMilestoneAchieved(milestoneId: milestoneId, achieved: true);

    ProjectRow row = (await store.listProjects()).single;
    final int? achievedAt = row.milestones.single.achievedAt;
    expect(achievedAt, isNotNull, reason: '勾完成要写 achieved_at');
    expect(achievedAt! > 0, isTrue, reason: 'achieved_at 是 Unix 毫秒');

    List<TodoData> rows = await allTodoRows();
    expect(rows.length, 1);
    expect(rows.single.status, TodoStatus.done.code, reason: '对应待办置 done');
    expect(rows.single.completedAt, isNotNull, reason: 'completed_at 要写值');
    expect(await repos.todo.listOpen(), isEmpty, reason: '完成后从右栏消失');

    // 重复勾：幂等，保留第一次的时间戳。
    await store.setMilestoneAchieved(milestoneId: milestoneId, achieved: true);
    row = (await store.listProjects()).single;
    expect(row.milestones.single.achievedAt, achievedAt);

    await store.setMilestoneAchieved(milestoneId: milestoneId, achieved: false);

    row = (await store.listProjects()).single;
    expect(row.milestones.single.achievedAt, isNull, reason: '取消勾要清空');

    rows = await allTodoRows();
    expect(rows.single.status, TodoStatus.open.code, reason: '待办回 open');
    expect(rows.single.completedAt, isNull, reason: 'completed_at 要清空');
    expect((await repos.todo.listOpen()).length, 1, reason: '重新出现在右栏');
  });

  test('T6：定位不到对应待办 ⇒ 只写 achieved_at，不新建待办', () async {
    final String projectId = await store.createProject(name: '甲');
    final String milestoneId = await store.createMilestone(
      projectId: projectId,
      title: '没排期的任务',
    );
    expect(await allTodoRows(), isEmpty, reason: '没排期不该有待办');

    await store.setMilestoneAchieved(milestoneId: milestoneId, achieved: true);

    final ProjectRow row = (await store.listProjects()).single;
    expect(row.milestones.single.achievedAt, isNotNull);
    expect(
      await allTodoRows(),
      isEmpty,
      reason: '勾完成不能凭空造一条已完成待办',
    );
  });
}