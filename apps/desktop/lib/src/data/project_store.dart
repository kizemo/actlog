// =============================================================================
// 项目 · 写入通道（Task 56）
// =============================================================================
// 为什么不直接调仓储层：`packages\core_data` 里没有 `project` /
// `project_milestone` 的仓储，而本轮**不许动 `packages\**`**。所以落库走本文件：
// 用 `repos.oplog.writeWithOplog` 写业务表，与仓储层同一套账本规矩
// （`uuidV7()` + `nowMillis()` + `resolveDeviceId()` + `rev + 1`）—— 同步侧看到的
// 是正常记录，而不是裸 SQL 写进去的孤儿行。
//
// 「排期 ⇒ 待办」口径（Task 56 诉求 2；B23 D3.2 改日期语义）：
//   里程碑有日期 ⇒ 待办池里必须有一条 `todo`
//   （`status='open'`、`due_date=start_date ?? target_date`、
//     `project_id=<项目 id>`、`title=里程碑标题`）。
//   为什么开始日优先：项目任务取代的就是「排进今天」，它应当**在该开始的那天**
//   落到对应日期，而不是等到结束日才出现。
//   `todo` 表**没有**指向里程碑的指针列（列清单已核实），所以幂等判重只能用
//   「同 `project_id` + 同 `due_date` + 同 `title`」三元组：命中就更新既有行，
//   没命中才插入 —— 改期 N 次永远只留一条待办。
//   历史行（改语义前 `due_date` 写的是 `target_date`）还回落旧键再找一次，
//   否则「本来就有 `start_date` 的老任务」改期会多出一条待办。
//
// 已知代价（写在这里而不是藏起来）：同一项目里**标题相同且目标日相同**的两条
// 任务会共用同一条待办（`todo` 表没有里程碑指针，无法区分）。这不是本文件能
// 在零 schema 变更下绕开的限制。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart'
    hide nowMillis, Project, ProjectMilestone;
import 'package:core_domain/core_domain.dart'
    show PlanSourceType, TodoStatus, Validate;
import 'package:drift/drift.dart';

import '../widgets/timeline/timeline_store.dart';

/// 目标实体不存在时的类型化异常（任务行 / 项目行被删，或 id 写错）。
///
/// 为什么不直接用 [StateError]：这一句要上屏，而**上屏的文案必须能本地化**
/// —— 数据层不知道当前语言，所以这里只带「是哪一类实体 + 它的 id」两个事实，
/// 由 UI 层查 l10n 表拼出面向用户的那一句（`projectsMilestoneMissing` /
/// `projectsProjectMissing`）。若在数据层就把中文写死，英文态会露中文。
///
/// [toString] 刻意保持 ASCII：它会进日志，也可能被没有 l10n 上下文的地方直接
/// 打印，中文在这里没有任何好处（先例：`app_localizations.dart` 的
/// `projectDomainLabel` 对未知 key 原样返回）。
class MissingEntityException implements Exception {
  /// 构造。
  const MissingEntityException({required this.kind, required this.id});

  /// 实体类别：[milestoneKind] = 任务，[projectKind] = 项目。
  final String kind;

  /// 找不到的那一行的 id。
  final String id;

  /// 任务类别的 [kind] 取值。
  static const String milestoneKind = 'milestone';

  /// 项目类别的 [kind] 取值。
  static const String projectKind = 'project';

  @override
  String toString() => 'MissingEntityException(kind: $kind, id: $id)';
}

/// 校验失败的可判别异常：数据层只给**错误码**，不带任何面向用户的文案。
///
/// 为什么不把中文写在数据层：数据层不知道当前语言，中文一上屏，英文态就会
/// 露中文。这里只给码，面向用户的那一句由界面层查 l10n 表拼（先例：
/// [MissingEntityException]）。
///
/// 继承 [ArgumentError]：既有调用点按 `ArgumentError` 断言参数不合法，继承
/// 之后那些断言照样成立；[code] 让界面层能把同一个异常映射到对应语言的那句。
class ProjectValidationError extends ArgumentError {
  /// 构造。
  ProjectValidationError(this.code, {Object? invalidValue, String? name})
      : super.value(invalidValue, name, code);

  /// 错误码（取值见本类的静态常量）。
  final String code;

  /// 错误码：项目名称为空。
  static const String nameRequired = 'project.name.required';

  /// 错误码：任务标题为空。
  static const String taskTitleRequired = 'project.task_title.required';

  /// 错误码：排期来源类型既不是 `project` 也不是 `increment`。
  static const String sourceTypeInvalid = 'project.source_type.invalid';

  /// 错误码：日期不是 `YYYY-MM-DD` 格式。
  static const String dateFormatInvalid = 'project.date_format.invalid';

  /// 错误码：任务起止日期的先后顺序反了（`start_date > target_date`）。
  ///
  /// 两端各自合法、但区间不成立 —— 与 [dateFormatInvalid]（格式错）分开：
  /// 界面层要说的是「开始不能晚于结束」，而不是「日期格式不对」。
  static const String dateRangeInvalid = 'project.date_range.invalid';

  @override
  String toString() => 'ProjectValidationError(code: $code)';
}

/// 一条任务（`project_milestone` 的一行）。
class MilestoneRow {
  /// 构造。
  const MilestoneRow({
    required this.id,
    required this.projectId,
    required this.title,
    required this.targetDate,
    required this.note,
    this.startDate,
    this.achievedAt,
  });

  /// `project_milestone.id`。
  final String id;

  /// 所属项目 id（`project_milestone.project_id`）。
  final String projectId;

  /// 任务标题。
  final String title;

  /// 目标日（`YYYY-MM-DD`）；`null` = 未排期。
  final String? targetDate;

  /// 任务开始日（`start_date`，`YYYY-MM-DD`）；`null` = 单日任务 / 未登记。
  ///
  /// 可选字段：既有调用点（`task56_*` 用例）直接构造 [MilestoneRow] 时不传它，
  /// 语义就是「只在 [targetDate] 那天做」。
  final String? startDate;

  /// 备注。
  final String note;

  /// 达成时刻（`project_milestone.achieved_at`，Unix 毫秒）；`null` = 未达成。
  ///
  /// 可选字段：既有调用点（`task56_*` 用例）直接构造 [MilestoneRow] 时不传它，
  /// 语义就是「未达成」，与库里 `achieved_at IS NULL` 一致。
  final int? achievedAt;
}

/// 一个项目 + 它的全部任务。
class ProjectRow {
  /// 构造。
  const ProjectRow({
    required this.id,
    required this.name,
    required this.goal,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.milestones,
    this.domain = '',
  });

  /// `project.id`。
  final String id;

  /// 项目名称。
  final String name;

  /// 目标描述。
  final String goal;

  /// 开始日期（`YYYY-MM-DD`）；`null` = 未定。
  final String? startDate;

  /// 结束日期（`YYYY-MM-DD`）；`null` = 未定。
  final String? endDate;

  /// 项目状态（`active` / `paused` / `done` / `cancelled`）。
  final String status;

  /// 该项目的全部任务（按目标日升序，未排期的排在最后）。
  final List<MilestoneRow> milestones;

  /// 所属领域（`project.domain`）：稳定的英文小写 key，例如 `career`。
  ///
  /// **空串 = 未分类**（Task 59 之前的项目、以及新建时没选领域的项目都落在
  /// 这一桶）。显示文案不走本字段，由界面层按 key 本地化。
  final String domain;

  /// 项目**实际**开始日：由任务区间派生，不再由用户手填。
  ///
  /// 规则：取全部任务里最早的一个「开始日」——任务的
  /// `startDate ?? targetDate`（未登记开始日的任务按单日任务算，起点就是目标日）。
  /// 一个任务都没有 ⇒ 回落到项目自身登记过的 [startDate]（历史数据 / 同步数据
  /// 仍有列值，不做丢弃）。两者都没有 ⇒ `null`。
  ///
  /// 比较用 ISO 字符串的字典序：`YYYY-MM-DD` 定长零填充，字典序即时间序，
  /// 不需要解析成 `DateTime`（也就不引入时区问题）。
  String? get effectiveStartDate {
    String? best;
    for (final MilestoneRow milestone in milestones) {
      final String? candidate = milestone.startDate ?? milestone.targetDate;
      if (candidate == null) {
        continue;
      }
      if (best == null || candidate.compareTo(best) < 0) {
        best = candidate;
      }
    }
    return best ?? startDate;
  }

  /// 项目**实际**结束日：由任务区间派生（取最晚的 [MilestoneRow.targetDate]）。
  ///
  /// 一个可解析的目标日都没有 ⇒ 回落到项目自身登记过的 [endDate]；仍无 ⇒ `null`。
  String? get effectiveEndDate {
    String? best;
    for (final MilestoneRow milestone in milestones) {
      final String? candidate = milestone.targetDate;
      if (candidate == null) {
        continue;
      }
      if (best == null || candidate.compareTo(best) > 0) {
        best = candidate;
      }
    }
    return best ?? endDate;
  }
}

/// 一条增量（`project_increment` 的一行）。
class IncrementRow {
  /// 构造。
  const IncrementRow({
    required this.id,
    required this.projectId,
    required this.date,
    required this.progress,
    required this.blockers,
    required this.nextStep,
    required this.planItemId,
  });

  /// `project_increment.id`。
  final String id;

  /// 所属项目 id。
  final String projectId;

  /// 增量日期（`YYYY-MM-DD`）。
  final String date;

  /// 进展。
  final String progress;

  /// 阻塞项。
  final String blockers;

  /// 下一步。
  final String nextStep;

  /// 关联的计划条目 id；`null` = 当天没有指向本项目的计划行。
  final String? planItemId;
}

/// 一条排进某一天的计划行（`plan_item` 里来源指向「项目 / 增量」的行）。
class ScheduledItem {
  /// 构造。
  const ScheduledItem({
    required this.id,
    required this.date,
    required this.title,
    required this.sourceType,
    required this.sourceId,
    required this.status,
    required this.startMinute,
  });

  /// `plan_item.id`。
  final String id;

  /// 所属日历日（`YYYY-MM-DD`）。
  final String date;

  /// 标题快照。
  final String title;

  /// 来源类型（`project` / `increment`）。
  final String sourceType;

  /// 来源 id（`project.id` 或 `project_increment.id`）。
  final String? sourceId;

  /// 状态（`pending` / `done` / `skipped` ...）。
  final String status;

  /// 计划开始时刻（分钟）；`null` = 未定。
  final int? startMinute;
}

/// 一个「停滞」的项目：连续 [thresholdDays] 天没有增量。
class ProjectStall {
  /// 构造。
  const ProjectStall({
    required this.projectId,
    required this.name,
    required this.daysSinceIncrement,
  });

  /// 项目 id。
  final String projectId;

  /// 项目名称。
  final String name;

  /// 距上一次增量（零增量时距项目建立）过去了几天。
  final int daysSinceIncrement;
}

/// 项目的写入通道：一个数据库句柄 + 一个账本写入器。
///
/// 所有写操作都走 `repos.oplog.writeWithOplog`，不裸写 SQL。
class ProjectStore {
  /// 创建通道。
  ProjectStore(this.repos);

  /// 仓储集合（只用它的 `db` 与 `oplog`）。
  final FluxLogRepositories repos;

  FluxLogDatabase get _db => repos.db;

  /// 列出全部未删除项目（按创建时间升序），每个项目带上它的任务。
  Future<List<ProjectRow>> listProjects() async {
    final List<ProjectData> projects =
        await (_db.select(_db.project)..where((t) => t.deletedAt.isNull())).get();
    if (projects.isEmpty) {
      return const <ProjectRow>[];
    }
    final List<ProjectMilestoneData> milestones =
        await (_db.select(_db.projectMilestone)
              ..where((t) => t.deletedAt.isNull()))
            .get();

    final Map<String, List<MilestoneRow>> grouped = <String, List<MilestoneRow>>{};
    for (final ProjectMilestoneData row in milestones) {
      grouped.putIfAbsent(row.projectId, () => <MilestoneRow>[]).add(
            MilestoneRow(
              id: row.id,
              projectId: row.projectId,
              title: row.title,
              targetDate: row.targetDate,
              note: row.note,
              startDate: row.startDate,
              achievedAt: row.achievedAt,
            ),
          );
    }
    for (final List<MilestoneRow> list in grouped.values) {
      list.sort(_compareMilestones);
    }

    final List<ProjectData> sorted = List<ProjectData>.of(projects)
      ..sort((ProjectData a, ProjectData b) {
        final int byTime = a.createdAt.compareTo(b.createdAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });

    return sorted
        .map(
          (ProjectData row) => ProjectRow(
            id: row.id,
            name: row.name,
            goal: row.goal,
            startDate: row.startDate,
            endDate: row.endDate,
            status: row.status,
            milestones:
                grouped[row.id] ?? const <MilestoneRow>[],
            domain: row.domain,
          ),
        )
        .toList(growable: false);
  }

  /// 新建项目，返回新的 `project.id`。
  ///
  /// [startDate] / [endDate] 留 `null` 表示「未定」（列存 NULL，不写空串占位）；
  /// 给了就必须是真实日历日（`Validate.calendarDate`），否则抛
  /// `DomainValidationException` 且**不留下任何写入**。
  ///
  /// [domain] 是稳定的英文小写领域 key（`career` / `wealth` / `family` /
  /// `learning` / `social` / `health`）；留空串 = 未分类。列上**没有** CHECK
  /// 约束（自由文本），所以这里不校验取值域 —— 同步进来的历史 key 照样能存。
  Future<String> createProject({
    required String name,
    String goal = '',
    String? startDate,
    String? endDate,
    String domain = '',
  }) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ProjectValidationError(
        ProjectValidationError.nameRequired,
        invalidValue: name,
        name: 'name',
      );
    }
    if (startDate != null) {
      Validate.calendarDate(startDate, 'startDate');
    }
    if (endDate != null) {
      Validate.calendarDate(endDate, 'endDate');
    }

    final String id = uuidV7();
    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();

    await repos.oplog.writeWithOplog<void>(
      table: 'project',
      id: id,
      changedFields: <String, Object?>{
        'name': trimmed,
        'goal': goal,
        'start_date': startDate,
        'end_date': endDate,
        'domain': domain,
        'status': 'active',
      },
      write: () => _db.into(_db.project).insert(
            ProjectCompanion.insert(
              id: id,
              name: trimmed,
              goal: Value<String>(goal),
              startDate: Value<String?>(startDate),
              endDate: Value<String?>(endDate),
              domain: Value<String>(domain),
              createdAt: ts,
              updatedAt: ts,
              originDeviceId: deviceId,
            ),
          ),
    );
    return id;
  }

  /// 新建任务（项目下的一条里程碑），返回新的 `project_milestone.id`。
  ///
  /// 给了 [startDate] 或 [targetDate] 就**同时**在待办池里落一条待办（诉求 2 的
  /// 接线点）：`status='open'`、`due_date = startDate ?? targetDate`、
  /// `project_id=<项目 id>`、`title=<任务标题>`。
  ///
  /// [targetDate] 留 `null` = 未排期 ⇒ 不落待办（甘特图上也不画块）。
  ///
  /// [startDate] 是任务开始日（可空）。两者都给就必须满足
  /// `startDate <= targetDate`，否则抛
  /// [ProjectValidationError.dateRangeInvalid]，且**不留下任何写入**。
  Future<String> createMilestone({
    required String projectId,
    required String title,
    String? startDate,
    String? targetDate,
    String note = '',
  }) async {
    final String trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ProjectValidationError(
        ProjectValidationError.taskTitleRequired,
        invalidValue: title,
        name: 'title',
      );
    }
    if (startDate != null) {
      Validate.calendarDate(startDate, 'startDate');
    }
    if (targetDate != null) {
      Validate.calendarDate(targetDate, 'targetDate');
    }
    _validateRange(startDate, targetDate);

    final String id = uuidV7();
    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();

    await repos.oplog.writeWithOplog<void>(
      table: 'project_milestone',
      id: id,
      changedFields: <String, Object?>{
        'project_id': projectId,
        'title': trimmed,
        'start_date': startDate,
        'target_date': targetDate,
      },
      write: () => _db.into(_db.projectMilestone).insert(
            ProjectMilestoneCompanion.insert(
              id: id,
              projectId: projectId,
              title: trimmed,
              startDate: Value<String?>(startDate),
              targetDate: Value<String?>(targetDate),
              note: Value<String>(note),
              createdAt: ts,
              updatedAt: ts,
              originDeviceId: deviceId,
            ),
          ),
    );

    final String? todoDueDate = _todoDueDateOf(startDate, targetDate);
    if (todoDueDate != null) {
      await _reconcileTodo(
        projectId: projectId,
        title: trimmed,
        dueDate: todoDueDate,
        deviceId: deviceId,
        ts: ts,
      );
    }
    return id;
  }

  /// 改一条任务的目标日（幂等：改期 N 次，待办池里永远只有 1 条 open 待办）。
  ///
  /// [targetDate] 传 `null` = 取消排期 ⇒ 只把既有 open 待办的 `due_date` 清空，
  /// **不新建、也不删除**那条待办（事情还在，只是没有截止日了）。
  ///
  /// 判重键（B24 · D7）：`project_id` + `title` + `status='open'` + 未删除，
  /// **不含 `due_date`**。命中就地把它的 `due_date` 改成新口径值；没命中且新的
  /// `due_date` 非空才新建一条。历史 `done` 行永远不动，也不参与判重。
  ///
  /// 这条键的来由：`todo` 表没有指向里程碑的指针列，只能靠「项目 + 标题」认人；
  /// 旧实现把旧的 `due_date` 也塞进键里，于是「待办被单独勾完成」或「日期被别处
  /// 改过」时命中不到 ⇒ 再 INSERT 一条 ⇒ 同一条任务在右栏出现两条（真机活库
  /// `第一部分` 就是 `done 2026-12-12` + `open 2026-11-28` 两条）。
  ///
  /// `due_date` 口径是**开始日优先**（`start_date ?? target_date`，B23 D3.2），
  /// 所以任务本来就有 `start_date` 时，只改目标日并不会移动待办日期（会把同一个
  /// 值再写一遍，等价于无变化）。
  Future<void> setMilestoneTargetDate({
    required String milestoneId,
    required String? targetDate,
  }) async {
    if (targetDate != null) {
      Validate.calendarDate(targetDate, 'targetDate');
    }
    final ProjectMilestoneData? milestone =
        await (_db.select(_db.projectMilestone)
              ..where((t) => t.id.equals(milestoneId)))
            .getSingleOrNull();
    if (milestone == null || milestone.deletedAt != null) {
      throw MissingEntityException(
        kind: MissingEntityException.milestoneKind,
        id: milestoneId,
      );
    }

    final String? newDueDate = _todoDueDateOf(milestone.startDate, targetDate);
    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();

    await repos.oplog.writeWithOplog<void>(
      table: 'project_milestone',
      id: milestoneId,
      changedFields: <String, Object?>{'target_date': targetDate},
      write: () =>
          (_db.update(_db.projectMilestone)..where((t) => t.id.equals(milestoneId)))
              .write(
        ProjectMilestoneCompanion(
          targetDate: Value<String?>(targetDate),
          updatedAt: Value<int>(ts),
          originDeviceId: Value<String>(deviceId),
          rev: Value<int>(milestone.rev + 1),
        ),
      ),
    );

    // B24 · D7：按「同项目 + 同标题 + open」定位那条待办 —— **不再**把旧的
    // `due_date` 当键，否则「待办已单独勾完成」或「日期被别处改过」时命中不到，
    // 会 INSERT 第二条 open 行。
    await _reconcileTodo(
      projectId: milestone.projectId,
      title: milestone.title,
      dueDate: newDueDate,
      deviceId: deviceId,
      ts: ts,
    );
  }

  /// 设置既有项目的一个任务的完整区间（开始日 + 目标日）。
  ///
  /// 一次写清两列，避免「先改开始、再改结束」中间态被同步进程看到半截区间。
  /// 校验与 [createMilestone] 同口径：两端各自合法（`Validate.calendarDate`），
  /// 且 `startDate <= targetDate`，否则抛 [ProjectValidationError.dateRangeInvalid]。
  ///
  /// 待办池的联动与 [setMilestoneTargetDate] 完全一致（B24 · D7 判重键
  /// 「项目 + 标题 + open」，**不含 `due_date`**）：命中的就是既有那条 open
  /// 待办，只把 `due_date` 重写为新口径的值，待办条数不会增长。
  Future<void> setMilestoneRange({
    required String milestoneId,
    required String? startDate,
    required String? targetDate,
  }) async {
    if (startDate != null) {
      Validate.calendarDate(startDate, 'startDate');
    }
    if (targetDate != null) {
      Validate.calendarDate(targetDate, 'targetDate');
    }
    _validateRange(startDate, targetDate);

    final ProjectMilestoneData? milestone =
        await (_db.select(_db.projectMilestone)
              ..where((t) => t.id.equals(milestoneId)))
            .getSingleOrNull();
    if (milestone == null || milestone.deletedAt != null) {
      throw MissingEntityException(
        kind: MissingEntityException.milestoneKind,
        id: milestoneId,
      );
    }

    final String? newDueDate = _todoDueDateOf(startDate, targetDate);
    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();

    await repos.oplog.writeWithOplog<void>(
      table: 'project_milestone',
      id: milestoneId,
      changedFields: <String, Object?>{
        'start_date': startDate,
        'target_date': targetDate,
      },
      write: () =>
          (_db.update(_db.projectMilestone)..where((t) => t.id.equals(milestoneId)))
              .write(
        ProjectMilestoneCompanion(
          startDate: Value<String?>(startDate),
          targetDate: Value<String?>(targetDate),
          updatedAt: Value<int>(ts),
          originDeviceId: Value<String>(deviceId),
          rev: Value<int>(milestone.rev + 1),
        ),
      ),
    );

    // B24 · D7：与 `setMilestoneTargetDate` 同一条判重键（项目 + 标题 + open）。
    await _reconcileTodo(
      projectId: milestone.projectId,
      title: milestone.title,
      dueDate: newDueDate,
      deviceId: deviceId,
      ts: ts,
    );
  }

  /// 勾 / 取消勾一条任务的「完成」状态（B23 D7）。
  ///
  /// 一次写两处，语义上是同一个动作：
  /// 1. `project_milestone.achieved_at`：`achieved == true` 写 Unix 毫秒
  ///    （重复勾保留第一次的时间戳，不改写成现在），`false` 写 `null`；
  /// 2. 对应的那条待办同步成 `done` / `open`，`completed_at` 随之写 / 清。
  ///
  /// 「对应哪条待办」走 [_findLinkedTodo]（同项目 + 同标题 + 同 `due_date`）。
  /// 找不到（比如任务从没排过期，从来没生成过待办）⇒ 只写 `achieved_at`，
  /// 不报错、**也不凭空造一条已完成待办**。状态已是目标值时跳过写库（幂等）。
  Future<void> setMilestoneAchieved({
    required String milestoneId,
    required bool achieved,
  }) async {
    final ProjectMilestoneData? milestone =
        await (_db.select(_db.projectMilestone)
              ..where((t) => t.id.equals(milestoneId)))
            .getSingleOrNull();
    if (milestone == null || milestone.deletedAt != null) {
      throw MissingEntityException(
        kind: MissingEntityException.milestoneKind,
        id: milestoneId,
      );
    }

    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();
    final int? achievedAt = achieved ? (milestone.achievedAt ?? ts) : null;

    await repos.oplog.writeWithOplog<void>(
      table: 'project_milestone',
      id: milestoneId,
      changedFields: <String, Object?>{'achieved_at': achievedAt},
      write: () =>
          (_db.update(_db.projectMilestone)..where((t) => t.id.equals(milestoneId)))
              .write(
        ProjectMilestoneCompanion(
          achievedAt: Value<int?>(achievedAt),
          updatedAt: Value<int>(ts),
          originDeviceId: Value<String>(deviceId),
          rev: Value<int>(milestone.rev + 1),
        ),
      ),
    );

    // 待办侧：取消完成要能找到已 done 的那条，所以这里不能限定 open。
    final TodoData? linked = await _findLinkedTodo(milestone, openOnly: false);
    if (linked == null) {
      return;
    }
    final bool isDone = linked.status == TodoStatus.done.code;
    if (isDone == achieved) {
      return;
    }
    await _setTodoDone(
      row: linked,
      done: achieved,
      deviceId: deviceId,
      ts: ts,
    );
  }

  /// 区间校验：两端都非空且开始晚于结束 ⇒ 抛 [ProjectValidationError]。
  static void _validateRange(String? startDate, String? targetDate) {
    if (startDate == null || targetDate == null) {
      return;
    }
    if (startDate.compareTo(targetDate) > 0) {
      throw ProjectValidationError(
        ProjectValidationError.dateRangeInvalid,
        invalidValue: '$startDate..$targetDate',
        name: 'dateRange',
      );
    }
  }

  /// 设置既有项目的所属领域（空串 = 未分类 = 清除）。
  ///
  /// 走 oplog ⇒ 同步侧能看到这次改领域。
  ///
  /// [domain] 是稳定的英文小写 key（`career` / `wealth` / `family` /
  /// `learning` / `social` / `health`）；列上**没有** CHECK 约束（自由文本），
  /// 所以这里不校验取值域 —— 同步进来的历史 key 照样能存。
  ///
  /// `writeWithOplog` **不会**自动 bump `rev`（`oplog_writer.dart:106-124`），
  /// 所以 `rev` 必须在这里手动 +1，与 `setMilestoneTargetDate` 同一口径。
  Future<void> setProjectDomain({
    required String projectId,
    required String domain,
  }) async {
    final ProjectData? project =
        await (_db.select(_db.project)..where((t) => t.id.equals(projectId)))
            .getSingleOrNull();
    if (project == null || project.deletedAt != null) {
      throw MissingEntityException(
        kind: MissingEntityException.projectKind,
        id: projectId,
      );
    }

    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();

    await repos.oplog.writeWithOplog<void>(
      table: 'project',
      id: projectId,
      changedFields: <String, Object?>{'domain': domain},
      write: () =>
          (_db.update(_db.project)..where((t) => t.id.equals(projectId)))
              .write(
        ProjectCompanion(
          domain: Value<String>(domain),
          updatedAt: Value<int>(ts),
          originDeviceId: Value<String>(deviceId),
          rev: Value<int>(project.rev + 1),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // B26：就地改名（项目标题 / 任务行标题）
  // ---------------------------------------------------------------------------

  /// 改项目名称（项目页标题就地编辑的唯一入口，B26 · D3）。
  ///
  /// 校验与 [createProject] 同口径：`trim()` 后为空抛
  /// [ProjectValidationError.nameRequired]，界面据此回退并提示（C16/C17）；
  /// 非空则落 `trim()` 之后的值，免得「改个名字顺手带上两个尾空格」。
  ///
  /// 值与库里完全一致时**早退不写库**：否则点进输入框、一个字不改、回车，
  /// 也会涨一条 `rev+1` 的 oplog（C14「值未变零写库」）。
  Future<void> renameProject({
    required String projectId,
    required String name,
  }) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ProjectValidationError(
        ProjectValidationError.nameRequired,
        invalidValue: name,
        name: 'name',
      );
    }

    final ProjectData? project =
        await (_db.select(_db.project)..where((t) => t.id.equals(projectId)))
            .getSingleOrNull();
    if (project == null || project.deletedAt != null) {
      throw MissingEntityException(
        kind: MissingEntityException.projectKind,
        id: projectId,
      );
    }
    if (project.name == trimmed) {
      return;
    }

    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();

    await repos.oplog.writeWithOplog<void>(
      table: 'project',
      id: projectId,
      changedFields: <String, Object?>{'name': trimmed},
      write: () =>
          (_db.update(_db.project)..where((t) => t.id.equals(projectId)))
              .write(
        ProjectCompanion(
          name: Value<String>(trimmed),
          updatedAt: Value<int>(ts),
          originDeviceId: Value<String>(deviceId),
          rev: Value<int>(project.rev + 1),
        ),
      ),
    );
  }

  /// 改任务标题（任务行标题就地编辑的唯一入口，B26 · D3）。
  ///
  /// 两处一起改，语义上是同一个动作：
  /// 1. `project_milestone.title`；
  /// 2. 已经生成的那条待办（[_findLinkedTodo]，判重键必须用**改名之前**的
  ///    标题）—— 不同步的话，待办池里会永远挂着一条对不上任务的旧标题。
  ///
  /// 待办侧刻意**不**走 [_reconcileTodo]：它按新标题判重，而改名前那条还在
  /// 库里 ⇒ 找不到 ⇒ INSERT 出第二条 open 待办。这里要的是「就地改名」。
  ///
  /// 值未变（`trim()` 后与库里一致）⇒ 早退、零写库（C14）。
  Future<void> renameMilestone({
    required String milestoneId,
    required String title,
  }) async {
    final String trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ProjectValidationError(
        ProjectValidationError.taskTitleRequired,
        invalidValue: title,
        name: 'title',
      );
    }

    final ProjectMilestoneData? milestone =
        await (_db.select(_db.projectMilestone)
              ..where((t) => t.id.equals(milestoneId)))
            .getSingleOrNull();
    if (milestone == null || milestone.deletedAt != null) {
      throw MissingEntityException(
        kind: MissingEntityException.milestoneKind,
        id: milestoneId,
      );
    }
    if (milestone.title == trimmed) {
      return;
    }

    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();

    await repos.oplog.writeWithOplog<void>(
      table: 'project_milestone',
      id: milestoneId,
      changedFields: <String, Object?>{'title': trimmed},
      write: () =>
          (_db.update(_db.projectMilestone)..where((t) => t.id.equals(milestoneId)))
              .write(
        ProjectMilestoneCompanion(
          title: Value<String>(trimmed),
          updatedAt: Value<int>(ts),
          originDeviceId: Value<String>(deviceId),
          rev: Value<int>(milestone.rev + 1),
        ),
      ),
    );

    final TodoData? linked = await _findLinkedTodo(milestone, openOnly: false);
    if (linked == null || linked.title == trimmed) {
      return;
    }
    await repos.oplog.writeWithOplog<void>(
      table: 'todo',
      id: linked.id,
      changedFields: <String, Object?>{'title': trimmed},
      write: () => (_db.update(_db.todo)..where((t) => t.id.equals(linked.id)))
          .write(
        TodoCompanion(
          title: Value<String>(trimmed),
          updatedAt: Value<int>(ts),
          originDeviceId: Value<String>(deviceId),
          rev: Value<int>(linked.rev + 1),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // P1 批次：排期联动 / 增量追加 / 停滞判定（Task 57）
  // ---------------------------------------------------------------------------

  /// 把「项目 / 增量」的一件事排进 [date]（两枚「→ 今天」按钮的**唯一**入口）。
  ///
  /// [sourceType] 只接受 `project` / `increment`（`plan_item.source_type` 的
  /// CHECK 里项目侧就这两态），[sourceId] 分别指向 `project.id` /
  /// `project_increment.id`。落库一律走 [TimelineStore.createFromProject] ——
  /// 计划行的账本路径只能有一份，本文件不另写 INSERT（否则两边静默分叉）。
  ///
  /// [startMinute] / [endMinute] 不给时按当天已有计划行的最大结束时刻顺延
  /// （见 [_nextStartMinute]），默认时长 30 分钟。
  Future<String> scheduleToDay({
    required String date,
    required PlanSourceType sourceType,
    required String sourceId,
    required String title,
    String detail = '',
    int? startMinute,
    int? endMinute,
  }) async {
    Validate.calendarDate(date, 'date');
    if (sourceType != PlanSourceType.project &&
        sourceType != PlanSourceType.increment) {
      throw ProjectValidationError(
        ProjectValidationError.sourceTypeInvalid,
        invalidValue: sourceType,
        name: 'sourceType',
      );
    }
    final int start = startMinute ?? await _nextStartMinute(date);
    return TimelineStore(repos).createFromProject(
      date: date,
      title: title,
      sourceType: sourceType.code,
      sourceId: sourceId,
      startMinute: start,
      endMinute: endMinute ?? (start + 30),
      detail: detail,
    );
  }

  /// 某个项目排出的全部计划行（`source_type` 为 `project` 或 `increment`）。
  ///
  /// `plan_item` **没有** `project_id` 列，所以只能经多态指针过滤：项目自己的
  /// 行是 `source_id = projectId`，增量的行是 `source_id IN (本项目增量 id)`。
  /// 增量集合为空时走单分支 —— `IN ()` 在 SQLite 里是语法错。
  ///
  /// 返回按日期升序、同日按开始时刻升序（未定时刻的排最后）。
  Future<List<ScheduledItem>> listByProject(String projectId) async {
    final List<String> incrementIds = await _incrementIds(projectId);
    final List<PlanItemData> rows = await (_db.select(_db.planItem)
          ..where((t) {
            final Expression<bool> byProject =
                t.sourceType.equals(PlanSourceType.project.code) &
                    t.sourceId.equals(projectId);
            if (incrementIds.isEmpty) {
              return t.deletedAt.isNull() & byProject;
            }
            return t.deletedAt.isNull() &
                (byProject |
                    (t.sourceType.equals(PlanSourceType.increment.code) &
                        t.sourceId.isIn(incrementIds)));
          }))
        .get();
    final List<ScheduledItem> items = rows
        .map(
          (PlanItemData row) => ScheduledItem(
            id: row.id,
            date: row.date,
            title: row.title,
            sourceType: row.sourceType,
            sourceId: row.sourceId,
            status: row.status,
            startMinute: row.plannedStart,
          ),
        )
        .toList();
    items.sort((ScheduledItem a, ScheduledItem b) {
      final int byDate = a.date.compareTo(b.date);
      if (byDate != 0) {
        return byDate;
      }
      final int byStart =
          (a.startMinute ?? 24 * 60).compareTo(b.startMinute ?? 24 * 60);
      return byStart != 0 ? byStart : a.id.compareTo(b.id);
    });
    return List<ScheduledItem>.unmodifiable(items);
  }

  /// 某个项目的全部增量（日期倒序，同日按创建时刻倒序）。
  Future<List<IncrementRow>> listIncrements(String projectId) async {
    final List<ProjectIncrementData> rows =
        await (_db.select(_db.projectIncrement)
              ..where((t) => t.projectId.equals(projectId) & t.deletedAt.isNull()))
            .get();
    final List<ProjectIncrementData> sorted =
        List<ProjectIncrementData>.of(rows)
          ..sort((ProjectIncrementData a, ProjectIncrementData b) {
            final int byDate = b.date.compareTo(a.date);
            if (byDate != 0) {
              return byDate;
            }
            final int byTime = b.createdAt.compareTo(a.createdAt);
            return byTime != 0 ? byTime : b.id.compareTo(a.id);
          });
    return sorted
        .map(
          (ProjectIncrementData row) => IncrementRow(
            id: row.id,
            projectId: row.projectId,
            date: row.date,
            progress: row.progress,
            blockers: row.blockers,
            nextStep: row.nextStep,
            planItemId: row.planItemId,
          ),
        )
        .toList(growable: false);
  }

  /// 追加一条增量（**只 INSERT**，永不更新既有行），返回新的
  /// `project_increment.id`。
  ///
  /// 增量的语义是流水，写错了只能再追加一条更正 —— 所以这里没有 update /
  /// delete 的对偶方法。前端无增量时把提交按钮写成「写第一条增量」，两种文案
  /// 走同一条 INSERT。
  ///
  /// [planItemId] 自动派生：当天有指向本项目的计划行就挂上，没有就 `NULL`。
  /// `project_increment.plan_item_id` 的 FK 是 `ON DELETE SET NULL`，所以在
  /// 今日方格上删掉那条计划**不会**连带删增量，只会把指针置空。
  Future<String> appendIncrement({
    required String projectId,
    required String date,
    String progress = '',
    String blockers = '',
    String nextStep = '',
  }) async {
    Validate.calendarDate(date, 'date');
    final String id = uuidV7();
    final int ts = nowMillis();
    final String deviceId = await repos.oplog.resolveDeviceId();
    final String? planItemId = await _planItemOn(projectId, date);

    await repos.oplog.writeWithOplog<void>(
      table: 'project_increment',
      id: id,
      changedFields: <String, Object?>{
        'project_id': projectId,
        'date': date,
        'plan_item_id': planItemId,
        'progress': progress,
        'blockers': blockers,
        'next_step': nextStep,
      },
      write: () => _db.into(_db.projectIncrement).insert(
            ProjectIncrementCompanion.insert(
              id: id,
              projectId: projectId,
              date: date,
              planItemId: Value<String?>(planItemId),
              progress: Value<String>(progress),
              blockers: Value<String>(blockers),
              nextStep: Value<String>(nextStep),
              createdAt: ts,
              updatedAt: ts,
              originDeviceId: deviceId,
            ),
          ),
    );
    return id;
  }

  /// 连续 [thresholdDays] 天没有增量的 active 项目（温和停滞提示的数据源）。
  ///
  /// 起算点 = `max(最近一条增量的日期, 项目建立日)`：
  ///  - 有增量 ⇒ 从最近那条算；同一天写 10 条也只算 0 天。
  ///  - 零增量 ⇒ 从项目建立日算（派工书只写「距最近增量」，零增量时无定义，
  ///    不拿 `epoch` 当起点 —— 那样每个新项目一出生就被判停滞）。
  ///
  /// 只取 `status = 'active'` 且未删除的项目；`paused` / `done` / `cancelled`
  /// 不该被催。
  Future<List<ProjectStall>> stalledProjects({
    required String todayIso,
    int thresholdDays = 3,
  }) async {
    Validate.calendarDate(todayIso, 'todayIso');
    final List<ProjectData> projects = await (_db.select(_db.project)
          ..where((t) => t.deletedAt.isNull() & t.status.equals('active')))
        .get();
    if (projects.isEmpty) {
      return const <ProjectStall>[];
    }
    final List<ProjectIncrementData> increments =
        await (_db.select(_db.projectIncrement)
              ..where((t) => t.deletedAt.isNull()))
            .get();
    final Map<String, String> latestByProject = <String, String>{};
    for (final ProjectIncrementData row in increments) {
      final String? current = latestByProject[row.projectId];
      if (current == null || row.date.compareTo(current) > 0) {
        latestByProject[row.projectId] = row.date;
      }
    }
    final List<ProjectStall> stalls = <ProjectStall>[];
    for (final ProjectData project in projects) {
      final String? latest = latestByProject[project.id];
      final String floor = latest ?? _isoOfMillis(project.createdAt);
      final int days = _daysBetween(floor, todayIso);
      if (days >= thresholdDays) {
        stalls.add(
          ProjectStall(
            projectId: project.id,
            name: project.name,
            daysSinceIncrement: days,
          ),
        );
      }
    }
    stalls.sort((ProjectStall a, ProjectStall b) {
      final int byDays = b.daysSinceIncrement.compareTo(a.daysSinceIncrement);
      return byDays != 0 ? byDays : a.projectId.compareTo(b.projectId);
    });
    return List<ProjectStall>.unmodifiable(stalls);
  }

  /// 本项目的全部未删增量 id（只给 [listByProject] 拼 `IN (...)` 用）。
  Future<List<String>> _incrementIds(String projectId) async {
    final List<ProjectIncrementData> rows =
        await (_db.select(_db.projectIncrement)
              ..where((t) => t.projectId.equals(projectId) & t.deletedAt.isNull()))
            .get();
    return rows.map((ProjectIncrementData row) => row.id).toList(growable: false);
  }

  /// 当天指向本项目的**第一条**计划行（[appendIncrement] 派生 `plan_item_id`）。
  Future<String?> _planItemOn(String projectId, String date) async {
    final List<ScheduledItem> items = await listByProject(projectId);
    for (final ScheduledItem item in items) {
      if (item.date == date) {
        return item.id;
      }
    }
    return null;
  }

  /// 当天新排一件事的默认开始时刻：接在既有计划行最后一件事之后。
  ///
  /// 规则：取当日未删计划行的最大 `planned_end`，向上吸附到 5 分钟；早于
  /// 08:00 一律从 08:00 起；超过 22:00 的封顶线则回落 08:00（不把事排到深夜）。
  /// 为什么不是固定 09:00：同一天排多个项目会全部叠在同一格上。
  Future<int> _nextStartMinute(String date) async {
    final List<PlanItemData> rows = await (_db.select(_db.planItem)
          ..where((t) => t.date.equals(date) & t.deletedAt.isNull()))
        .get();
    int latest = 0;
    for (final PlanItemData row in rows) {
      final int? end = row.plannedEnd;
      if (end != null && end > latest) {
        latest = end;
      }
    }
    const int floorMinutes = 8 * 60;
    const int ceilMinutes = 22 * 60;
    if (latest < floorMinutes) {
      return floorMinutes;
    }
    final int snapped = ((latest + 4) ~/ 5) * 5;
    return snapped > ceilMinutes ? floorMinutes : snapped;
  }

  /// 任务排序：目标日升序；未排期（`null`）的排最后；同日期按 id 破平局。
  static int _compareMilestones(MilestoneRow a, MilestoneRow b) {
    final String? da = a.targetDate;
    final String? db = b.targetDate;
    if (da == null && db == null) {
      return a.id.compareTo(b.id);
    }
    if (da == null) {
      return 1;
    }
    if (db == null) {
      return -1;
    }
    final int byDate = da.compareTo(db);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  }

  /// 任务的待办日期口径（B23 D3.2）：**开始日优先**，没有开始日才用目标日。
  ///
  /// 单一入口，`createMilestone` / `setMilestoneTargetDate` / `setMilestoneRange`
  /// 三处都必须走它，否则改期会算出不同的键 ⇒ 待办池里多出一条。
  static String? _todoDueDateOf(String? startDate, String? targetDate) =>
      startDate ?? targetDate;

  /// 找一条任务的「对应待办」，**只服务勾 / 取消勾完成通道**
  /// （[setMilestoneAchieved]）。
  ///
  /// B24 · D7 之后改期不再走这里：改期按「项目 + 标题 + open」判重
  /// （[_reconcileTodo]），否则「待办已被单独勾完成」时这里会命中不到、
  /// 再插一条新 open 行。这里保留日期键，是因为勾完成需要认准「当时那条」，
  /// 且 `openOnly: false` 要能找回已完成的历史行（取消勾时把它改回 open）。
  ///
  /// 先按当前新语义键（`start_date ?? target_date`）找；未命中且该任务还有
  /// 一个不同的历史 `target_date`，再按历史键找一次 —— 兼容「旧版本按
  /// `target_date` 建的待办」，否则有 `start_date` 的老任务勾完成会认错人。
  Future<TodoData?> _findLinkedTodo(
    ProjectMilestoneData milestone, {
    bool openOnly = true,
  }) async {
    final String? semantic = _todoDueDateOf(
      milestone.startDate,
      milestone.targetDate,
    );
    final TodoData? hit = await _findTodo(
      projectId: milestone.projectId,
      title: milestone.title,
      dueDate: semantic,
      openOnly: openOnly,
    );
    if (hit != null) {
      return hit;
    }
    final String? legacy = milestone.targetDate;
    if (legacy == null || legacy == semantic) {
      return null;
    }
    return _findTodo(
      projectId: milestone.projectId,
      title: milestone.title,
      dueDate: legacy,
      openOnly: openOnly,
    );
  }

  /// 勾 / 取消勾一条待办的完成状态。
  ///
  /// 不动 `_updateTodo` 的签名（它只负责标题与日期），单独走一条写路径，
  /// `completed_at` 口径与 `timeline_store.dart` 的 `_markTodoDone` 一致：
  /// 完成时写时间戳（已有时间戳就保留），取消完成时清空。
  Future<void> _setTodoDone({
    required TodoData row,
    required bool done,
    required String deviceId,
    required int ts,
  }) async {
    final String status =
        done ? TodoStatus.done.code : TodoStatus.open.code;
    final int? completedAt = done ? (row.completedAt ?? ts) : null;
    await repos.oplog.writeWithOplog<void>(
      table: 'todo',
      id: row.id,
      changedFields: <String, Object?>{
        'status': status,
        'completed_at': completedAt,
      },
      write: () => (_db.update(_db.todo)..where((t) => t.id.equals(row.id))).write(
            TodoCompanion(
              status: Value<String>(status),
              completedAt: Value<int?>(completedAt),
              updatedAt: Value<int>(ts),
              originDeviceId: Value<String>(deviceId),
              rev: Value<int>(row.rev + 1),
            ),
          ),
    );
  }

  /// 让一条任务在待办池里对应**唯一一条 open 待办**（B24 · D7）。
  ///
  /// 判重键是「同 `project_id` + 同 `title` + `status='open'` + 未删除」——
  /// **不含 `due_date`**。旧实现把旧的 `due_date` 也当键，一旦那条待办被单独
  /// 勾成 `done`、或日期被别处改过，就命中不到 ⇒ 再 INSERT 一条 open 行 ⇒
  /// 同一条任务在右栏出现两条（真机活库 `第一部分` 的缺陷形态）。
  ///
  /// [dueDate] 传 `null` = 取消排期：命中的既有 open 行只清 `due_date`，
  /// **不新建、也不删除**；没命中就什么都不做（事情还在，只是没有截止日）。
  ///
  /// 历史 `done` 行一律不动（B24 · D7），也不参与判重。
  Future<void> _reconcileTodo({
    required String projectId,
    required String title,
    required String? dueDate,
    required String deviceId,
    required int ts,
  }) async {
    final List<TodoData> open = await _findOpenTodos(
      projectId: projectId,
      title: title,
    );
    if (open.isNotEmpty) {
      await _updateTodo(
        row: open.first,
        dueDate: dueDate,
        title: title,
        deviceId: deviceId,
        ts: ts,
      );
      // 历史脏数据（同键多条 open）就地收敛：保留最早创建的一条，其余软删。
      for (final TodoData extra in open.skip(1)) {
        await _softDeleteTodo(row: extra, deviceId: deviceId, ts: ts);
      }
      return;
    }
    if (dueDate == null) {
      return;
    }
    await _insertTodo(
      projectId: projectId,
      title: title,
      dueDate: dueDate,
      deviceId: deviceId,
      ts: ts,
    );
  }

  /// 按「`project_id` + `title` + `due_date`」查一条待办，未删除，默认只要
  /// `open`（`openOnly: false` 时不限状态）。同键多条时取最早创建的那条
  /// （保证每次给同一个答案）。
  ///
  /// B24 · D7 之后这条查询只服务「勾 / 取消勾完成」通道（见 [_findLinkedTodo]）；
  /// 改期判重不再走它，改按 [_findOpenTodos] 的「项目 + 标题 + open」键。
  Future<TodoData?> _findTodo({
    required String projectId,
    required String title,
    required String? dueDate,
    bool openOnly = true,
  }) async {
    final List<TodoData> rows = await (_db.select(_db.todo)
          ..where((t) {
            final Expression<bool> base = t.deletedAt.isNull() &
                t.projectId.equals(projectId) &
                t.title.equals(title) &
                (dueDate == null
                    ? t.dueDate.isNull()
                    : t.dueDate.equals(dueDate));
            return openOnly
                ? base & t.status.equals(TodoStatus.open.code)
                : base;
          }))
        .get();
    if (rows.isEmpty) {
      return null;
    }
    final List<TodoData> sorted = List<TodoData>.of(rows)
      ..sort((TodoData a, TodoData b) {
        final int byTime = a.createdAt.compareTo(b.createdAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
    return sorted.first;
  }

  /// 列出「同项目 + 同标题」的全部 open 待办（未软删），按创建时间升序。
  ///
  /// B24 · D7 的判重键。返回**列表**而不是单条：历史库可能已经有同键多条 open
  /// （旧实现的缺陷留下的），调用方要能把多余的收敛掉 —— 保留 `first`，其余
  /// 走 [_softDeleteTodo]。
  Future<List<TodoData>> _findOpenTodos({
    required String projectId,
    required String title,
  }) async {
    final List<TodoData> rows = await (_db.select(_db.todo)
          ..where((t) => t.deletedAt.isNull() &
              t.projectId.equals(projectId) &
              t.title.equals(title) &
              t.status.equals(TodoStatus.open.code)))
        .get();
    final List<TodoData> sorted = List<TodoData>.of(rows)
      ..sort((TodoData a, TodoData b) {
        final int byTime = a.createdAt.compareTo(b.createdAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
    return sorted;
  }

  Future<void> _insertTodo({
    required String projectId,
    required String title,
    required String dueDate,
    required String deviceId,
    required int ts,
  }) async {
    final String id = uuidV7();
    await repos.oplog.writeWithOplog<void>(
      table: 'todo',
      id: id,
      changedFields: <String, Object?>{
        'title': title,
        'status': TodoStatus.open.code,
        'due_date': dueDate,
        'project_id': projectId,
      },
      write: () => _db.into(_db.todo).insert(
            TodoCompanion.insert(
              id: id,
              title: title,
              dueDate: Value<String>(dueDate),
              projectId: Value<String>(projectId),
              status: Value<String>(TodoStatus.open.code),
              createdAt: ts,
              updatedAt: ts,
              originDeviceId: deviceId,
            ),
          ),
    );
  }

  Future<void> _updateTodo({
    required TodoData row,
    required String? dueDate,
    required String title,
    required String deviceId,
    required int ts,
  }) async {
    await repos.oplog.writeWithOplog<void>(
      table: 'todo',
      id: row.id,
      changedFields: <String, Object?>{
        'title': title,
        'due_date': dueDate,
      },
      write: () => (_db.update(_db.todo)..where((t) => t.id.equals(row.id))).write(
            TodoCompanion(
              title: Value<String>(title),
              dueDate: Value<String?>(dueDate),
              updatedAt: Value<int>(ts),
              originDeviceId: Value<String>(deviceId),
              rev: Value<int>(row.rev + 1),
            ),
          ),
    );
  }

  /// 软删一条重复的 open 待办（写 `deleted_at` 墓碑，**不物理删**）。
  ///
  /// 与 `goal_store.dart` 的 `deleteGoal` 同一套写法：`isDelete: true` +
  /// `deletedAt`，同步侧看得见这次删除，`TodoRepository.listOpen()` 也不再列它
  /// （它按 `deleted_at IS NULL` 过滤）⇒ 右栏立刻少掉多余的那一条。
  Future<void> _softDeleteTodo({
    required TodoData row,
    required String deviceId,
    required int ts,
  }) async {
    await repos.oplog.writeWithOplog<void>(
      table: 'todo',
      id: row.id,
      isDelete: true,
      deletedAt: ts,
      write: () => (_db.update(_db.todo)..where((t) => t.id.equals(row.id))).write(
            TodoCompanion(
              deletedAt: Value<int>(ts),
              updatedAt: Value<int>(ts),
              originDeviceId: Value<String>(deviceId),
              rev: Value<int>(row.rev + 1),
            ),
          ),
    );
  }
}

/// 一条任务是否**逾期**：目标日已过、且尚未达成。
///
/// 三条同时成立才算逾期（任务 C 的全部规则）：
///  * `target_date != null` —— 没排期就谈不上逾期；
///  * `achieved_at == null` —— 已达成的不再催；
///  * `target_date < today` —— **当天到期不算逾期**（今天还有一整天可用）。
bool milestoneOverdue(MilestoneRow milestone, String todayIso) {
  final String? target = milestone.targetDate;
  if (target == null || milestone.achievedAt != null) {
    return false;
  }
  return target.compareTo(todayIso) < 0;
}

/// 把 `YYYY-MM-DD` 换成 UTC 零点（只算整日差，不掺时区 / DST）。
DateTime _utcOfIso(String iso) {
  final List<String> parts = iso.split('-');
  if (parts.length != 3) {
    throw ProjectValidationError(
      ProjectValidationError.dateFormatInvalid,
      invalidValue: iso,
      name: 'iso',
    );
  }
  return DateTime.utc(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

/// `toIso - fromIso` 的整日数。
int _daysBetween(String fromIso, String toIso) =>
    _utcOfIso(toIso).difference(_utcOfIso(fromIso)).inDays;

/// Unix 毫秒 → 本地日历日 `YYYY-MM-DD`（与 `today()` 的本地口径一致）。
String _isoOfMillis(int millis) {
  final DateTime local = DateTime.fromMillisecondsSinceEpoch(millis).toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year.toString().padLeft(4, '0')}-'
      '${two(local.month)}-${two(local.day)}';
}
