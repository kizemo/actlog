// =============================================================================
// l10n part：项目页（Task 56）
// =============================================================================
// 49 条，全部是无参 String getter（不新增插值方法 ⇒ 本 part 不进 `byMethod`）。
// 带数量的两条（「未排期 {n} 条」/「{n} 个项目」）与带 id 的两条（「任务 {id} 不存在」
// /「项目 {id} 不存在」）用占位符，由页面侧 `replaceAll` 插值。
//
// 键前缀统一 `projects-`（与 `settings-` / `about-` / `common-` / `shell-` /
// `domain-` 同一套规矩）。键登记在 `l10n_keys.dart` 的 `byGetter` 里。
// =============================================================================

/// 项目页文案。
abstract class ProjectsL10n {
  /// 页面标题。
  String get projectsTitle;

  /// 页面副标题。
  String get projectsSubtitle;

  /// 一个项目都没有时的空态。
  String get projectsEmpty;

  /// 新建项目按钮。
  String get projectsNewProjectAction;

  /// 项目名称输入框提示。
  String get projectsNameHint;

  /// 项目目标输入框提示。
  String get projectsGoalHint;

  /// 开始日期输入框提示。
  String get projectsStartHint;

  /// 结束日期输入框提示。
  String get projectsEndHint;

  /// 任务标题输入框提示。
  String get projectsTaskTitleHint;

  /// 目标日期输入框提示。
  String get projectsTargetDateHint;

  /// 任务起止日期还没选时的占位（按钮上显示）。
  String get projectsTaskRangePlaceholder;

  /// 校验失败：任务起止日期没选全。
  String get projectsTaskRangeRequired;

  /// 校验失败：任务开始日期晚于结束日期。
  String get projectsDateRangeInvalid;

  /// 添加任务按钮。
  String get projectsAddTaskAction;

  /// 改期按钮。
  String get projectsRescheduleAction;

  /// 未排期条数（`{n}` 由页面插值）。
  String get projectsUnscheduled;

  /// 项目下还没有任务时的空态。
  String get projectsNoTask;

  /// 项目没有设定起止日期。
  String get projectsNoDateRange;

  /// 甘特图画不出任何日期时的空态。
  String get projectsEmptyChart;

  /// 把项目整体排进今天。
  String get projectsScheduleTodayAction;

  /// 已排到某一天（`{date}` 由页面插值）。
  String get projectsScheduledOn;

  /// 增量区块标题。
  String get projectsIncrementTitle;

  /// 还没有增量时的提交按钮（动作即空态）。
  String get projectsIncrementEmptyAction;

  /// 增量「进展」输入提示。
  String get projectsIncrementProgressHint;

  /// 增量「阻塞项」输入提示。
  String get projectsIncrementBlockersHint;

  /// 增量「下一步」输入提示。
  String get projectsIncrementNextStepHint;

  /// 追加增量按钮（已有增量时）。
  String get projectsIncrementAddAction;

  /// 把一条增量排进今天。
  String get projectsIncrementToTodayAction;

  /// 增量只能追加的说明。
  String get projectsIncrementAppendOnly;

  /// 里程碑逾期标记。
  String get projectsMilestoneOverdue;

  /// 增量行摘要上的「摘录」标注。
  String get projectsIncrementExcerptTag;

  /// 「摘录」标注的悬停说明：原文在当天的日志里。
  String get projectsIncrementExcerptHint;

  /// 打开该条增量对应的当天日志原文。
  String get projectsIncrementOpenOriginalAction;

  /// 「按领域汇总的项目分布」面板标题。
  String get projectsDomainStatsTitle;

  /// 没有填所属领域的项目归到这一类。
  String get projectsDomainStatsUncategorized;

  /// 某个领域下的项目数（`{n}` 由 UI 层插值）。
  String get projectsDomainStatsCount;

  /// 新建项目表单里的「所属领域」字段标签。
  String get projectsDomainFieldLabel;

  /// 所属领域未选时的占位。
  String get projectsDomainUnset;

  /// 领域：事业。
  String get projectsDomainCareer;

  /// 领域：财富。
  String get projectsDomainWealth;

  /// 领域：家庭。
  String get projectsDomainFamily;

  /// 领域：学习。
  String get projectsDomainLearning;

  /// 领域：人际。
  String get projectsDomainSocial;

  /// 领域：健康。
  String get projectsDomainHealth;

  // ---------------------------------------------------------------------------
  // 校验失败 / 实体缺失文案
  //
  // 出处：`pages\projects_page.dart`（表单内联校验与日期校验）与
  // `data\project_store.dart`（任务 / 项目缺失 / 来源类型校验）。
  // ---------------------------------------------------------------------------

  /// 校验失败：日期不是 `YYYY-MM-DD` 格式。
  String get projectsInvalidDateFormat;

  /// 校验失败：格式对，但日历上没有这一天。
  String get projectsDateNotExist;

  /// 校验失败：项目名称为空。
  String get projectsNameRequired;

  /// 校验失败：任务标题为空。
  String get projectsTaskTitleRequired;

  /// 校验失败：排期来源类型既不是 `project` 也不是 `increment`。
  String get projectsSourceTypeInvalid;

  /// 校验失败：增量没有写进展。
  String get projectsProgressRequired;

  /// 任务不存在（`{id}` 由页面插值）。
  String get projectsMilestoneMissing;

  /// 项目不存在（`{id}` 由页面插值）。
  String get projectsProjectMissing;

  /// 任务动作：把任务标记为完成。
  String get projectsTaskDoneAction;

  /// 任务动作：取消任务的完成标记。
  String get projectsTaskUndoneAction;

  /// 任务徽标：已完成。
  String get projectsTaskAchievedBadge;

  /// 完成状态没保存成功。
  String get projectsTaskDoneFailed;

  /// 甘特图把手：拖动左边界调整开始日期。
  String get projectsGanttResizeStartHint;

  /// 甘特图把手：拖动右边界调整结束日期。
  String get projectsGanttResizeEndHint;
}

/// 项目页文案：简体中文。
mixin ProjectsZhL10n implements ProjectsL10n {
  @override
  String get projectsTitle => '项目';

  @override
  String get projectsSubtitle => '按目标日期排期，自动进入待办池';

  @override
  String get projectsEmpty => '还没有项目。先建一个项目，再往里加任务。';

  @override
  String get projectsNewProjectAction => '新建项目';

  @override
  String get projectsNameHint => '项目名称';

  @override
  String get projectsGoalHint => '目标（可留空）';

  @override
  String get projectsStartHint => '开始日期 YYYY-MM-DD';

  @override
  String get projectsEndHint => '结束日期 YYYY-MM-DD';

  @override
  String get projectsTaskTitleHint => '任务标题';

  @override
  String get projectsTargetDateHint => '目标日期 YYYY-MM-DD';

  @override
  String get projectsTaskRangePlaceholder => '选择起止日期';

  @override
  String get projectsTaskRangeRequired => '请选择起止日期';

  @override
  String get projectsDateRangeInvalid => '开始日期不能晚于结束日期';

  @override
  String get projectsAddTaskAction => '添加任务';

  @override
  String get projectsRescheduleAction => '改期';

  @override
  String get projectsUnscheduled => '未排期 {n} 条';

  @override
  String get projectsNoTask => '还没有任务';

  @override
  String get projectsNoDateRange => '未设定起止日期';

  @override
  String get projectsEmptyChart => '没有可排期的日期';

  @override
  String get projectsScheduleTodayAction => '＋ 排进今天';

  @override
  String get projectsScheduledOn => '已排 {date}';

  @override
  String get projectsIncrementTitle => '增量';

  @override
  String get projectsIncrementEmptyAction => '写第一条增量';

  @override
  String get projectsIncrementProgressHint => '这次推进了什么';

  @override
  String get projectsIncrementBlockersHint => '卡在哪里（可留空）';

  @override
  String get projectsIncrementNextStepHint => '下一步做什么（可留空）';

  @override
  String get projectsIncrementAddAction => '追加增量';

  @override
  String get projectsIncrementToTodayAction => '→ 今天';

  @override
  String get projectsIncrementAppendOnly => '增量只能追加；写错了就再写一条更正。';

  @override
  String get projectsMilestoneOverdue => '逾期';

  @override
  String get projectsIncrementExcerptTag => '摘录';

  @override
  String get projectsIncrementExcerptHint => '从当天的复盘摘录，原文在日志里';

  @override
  String get projectsIncrementOpenOriginalAction => '查看原文';

  @override
  String get projectsDomainStatsTitle => '领域分布';

  @override
  String get projectsDomainStatsUncategorized => '未分类';

  @override
  String get projectsDomainStatsCount => '{n} 个项目';

  @override
  String get projectsDomainFieldLabel => '所属领域';

  @override
  String get projectsDomainUnset => '未设置';

  @override
  String get projectsDomainCareer => '事业';

  @override
  String get projectsDomainWealth => '财富';

  @override
  String get projectsDomainFamily => '家庭';

  @override
  String get projectsDomainLearning => '学习';

  @override
  String get projectsDomainSocial => '人际';

  @override
  String get projectsDomainHealth => '健康';

  @override
  String get projectsInvalidDateFormat => '日期必须是 YYYY-MM-DD 格式';

  @override
  String get projectsDateNotExist => '这个日期不存在';

  @override
  String get projectsNameRequired => '项目名称不能为空';

  @override
  String get projectsTaskTitleRequired => '任务标题不能为空';

  @override
  String get projectsSourceTypeInvalid => '只接受 project / increment';

  @override
  String get projectsProgressRequired => '至少写一句这次推进了什么';

  @override
  String get projectsMilestoneMissing => '任务 {id} 不存在';

  @override
  String get projectsProjectMissing => '项目 {id} 不存在';

  @override
  String get projectsTaskDoneAction => '标记完成';

  @override
  String get projectsTaskUndoneAction => '取消完成';

  @override
  String get projectsTaskAchievedBadge => '已完成';

  @override
  String get projectsTaskDoneFailed => '完成状态没保存成功';

  @override
  String get projectsGanttResizeStartHint => '拖动左边界调整开始日期';

  @override
  String get projectsGanttResizeEndHint => '拖动右边界调整结束日期';
}

/// 项目页文案：English。
mixin ProjectsEnL10n implements ProjectsL10n {
  @override
  String get projectsTitle => 'Projects';

  @override
  String get projectsSubtitle =>
      'Schedule tasks by target date; they land in the todo pool';

  @override
  String get projectsEmpty =>
      'No project yet. Create one, then add tasks to it.';

  @override
  String get projectsNewProjectAction => 'New project';

  @override
  String get projectsNameHint => 'Project name';

  @override
  String get projectsGoalHint => 'Goal (optional)';

  @override
  String get projectsStartHint => 'Start date YYYY-MM-DD';

  @override
  String get projectsEndHint => 'End date YYYY-MM-DD';

  @override
  String get projectsTaskTitleHint => 'Task title';

  @override
  String get projectsTargetDateHint => 'Target date YYYY-MM-DD';

  @override
  String get projectsTaskRangePlaceholder => 'Pick start / end dates';

  @override
  String get projectsTaskRangeRequired => 'Pick the start and end dates';

  @override
  String get projectsDateRangeInvalid =>
      'Start date cannot be after the end date';

  @override
  String get projectsAddTaskAction => 'Add task';

  @override
  String get projectsRescheduleAction => 'Reschedule';

  @override
  String get projectsUnscheduled => '{n} unscheduled';

  @override
  String get projectsNoTask => 'No task yet';

  @override
  String get projectsNoDateRange => 'No start / end date';

  @override
  String get projectsEmptyChart => 'No date to lay out';

  @override
  String get projectsScheduleTodayAction => '+ Plan today';

  @override
  String get projectsScheduledOn => 'Planned {date}';

  @override
  String get projectsIncrementTitle => 'Increments';

  @override
  String get projectsIncrementEmptyAction => 'Write the first increment';

  @override
  String get projectsIncrementProgressHint => 'What moved forward';

  @override
  String get projectsIncrementBlockersHint => 'What is blocking it (optional)';

  @override
  String get projectsIncrementNextStepHint => 'Next step (optional)';

  @override
  String get projectsIncrementAddAction => 'Add increment';

  @override
  String get projectsIncrementToTodayAction => '→ Today';

  @override
  String get projectsIncrementAppendOnly =>
      'Increments are append-only; write a new one to correct.';

  @override
  String get projectsMilestoneOverdue => 'Overdue';

  @override
  String get projectsIncrementExcerptTag => 'Excerpt';

  @override
  String get projectsIncrementExcerptHint =>
      "Excerpted from that day's review; the original is in the log";

  @override
  String get projectsIncrementOpenOriginalAction => 'Open original';

  @override
  String get projectsDomainStatsTitle => 'By domain';

  @override
  String get projectsDomainStatsUncategorized => 'Uncategorized';

  @override
  String get projectsDomainStatsCount => '{n} projects';

  @override
  String get projectsDomainFieldLabel => 'Domain';

  @override
  String get projectsDomainUnset => 'Not set';

  @override
  String get projectsDomainCareer => 'Career';

  @override
  String get projectsDomainWealth => 'Wealth';

  @override
  String get projectsDomainFamily => 'Family';

  @override
  String get projectsDomainLearning => 'Learning';

  @override
  String get projectsDomainSocial => 'Social';

  @override
  String get projectsDomainHealth => 'Health';

  @override
  String get projectsInvalidDateFormat => 'Date must be in YYYY-MM-DD format';

  @override
  String get projectsDateNotExist => 'This date does not exist';

  @override
  String get projectsNameRequired => 'Project name cannot be empty';

  @override
  String get projectsTaskTitleRequired => 'Task title cannot be empty';

  @override
  String get projectsSourceTypeInvalid =>
      'Only project / increment is accepted';

  @override
  String get projectsProgressRequired =>
      'Write at least one line about what you progressed';

  @override
  String get projectsMilestoneMissing => 'Task {id} does not exist';

  @override
  String get projectsProjectMissing => 'Project {id} does not exist';

  @override
  String get projectsTaskDoneAction => 'Mark done';

  @override
  String get projectsTaskUndoneAction => 'Mark not done';

  @override
  String get projectsTaskAchievedBadge => 'Done';

  @override
  String get projectsTaskDoneFailed => 'Could not save completion status';

  @override
  String get projectsGanttResizeStartHint =>
      'Drag the left edge to change the start date';

  @override
  String get projectsGanttResizeEndHint =>
      'Drag the right edge to change the end date';
}
