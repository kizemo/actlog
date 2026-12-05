// =============================================================================
// 移动端新增文案（B58 W1）
// =============================================================================
// 为什么放在这里、而不是 `l10n/parts/*.dart`：
//
//  本项目的 l10n 不是 arb / `flutter gen-l10n`，而是「一个抽象类 + zh/en 两个
//  mixin」手写在 `lib/src/l10n/parts/` 的 13 个分片里。B58 W1+W2 的写集
//  （`docs/b58-w12-brief.md` §1）**不含** `l10n/`，所以本轮只能复用已有 key；
//  移动端确实需要的新文案集中在这个文件里，按 `AppLocalizations.language`
//  各给一份中/英字面量。
//
//  这是派工书 §3.4 明确允许的偏离，已在交付报告里登记。后续棒次若把
//  `l10n/parts/mobile.dart` 纳入写集，把这些 getter 原样搬过去即可 —— 名字
//  已经统一用 `mobile` 前缀，搬走时调用点一行不用改。
// =============================================================================

import '../l10n/app_localizations.dart';

/// 移动端（Android / iOS）专用文案。
extension MobileStrings on AppLocalizations {
  bool get _en => language == AppLanguage.en;

  // --- 底部导航 -------------------------------------------------------------

  /// 「今日概览」tab。
  String get mobileNavToday => _en ? 'Today' : '今日';

  /// 「记录」tab。
  String get mobileNavRecords => _en ? 'Records' : '记录';

  /// 「快速记一条」tab。
  String get mobileNavCapture => _en ? 'Add' : '记一条';

  // --- 通用 -----------------------------------------------------------------

  /// 数据目录标题（诊断信息，只在没有数据库容器的降级界面出现）。
  String get mobileDataDirLabel => _en ? 'Data directory' : '数据目录';

  /// 没有数据库容器时的说明。
  String get mobileOfflineNotice =>
      _en ? 'Data is not connected in this preview.' : '当前是预览：数据未连接。';

  /// 加载中。
  String get mobileLoading => _en ? 'Loading…' : '加载中…';

  /// 加载失败（带原因）。
  String mobileLoadFailed(String error) =>
      _en ? 'Failed to load: $error' : '加载失败：$error';

  /// 下拉刷新提示。
  String get mobilePullToRefresh => _en ? 'Pull to refresh' : '下拉刷新';

  // --- 今日概览 -------------------------------------------------------------

  /// 今日概览标题。
  String get mobileTodayTitle => _en ? 'Today at a glance' : '今日概览';

  /// 「今日条目」统计标签。
  String get mobileStatEntries => _en ? 'Entries today' : '今日条目';

  /// 「已完成」统计标签。
  String get mobileStatDone => _en ? 'Completed' : '已完成';

  /// 「习惯打卡」统计标签。
  String get mobileStatHabits => _en ? 'Habit check-ins' : '习惯打卡';

  /// 习惯打卡计数文案。
  String mobileHabitCount(int done, int total) => '$done / $total';

  /// 「最近条目」小节标题。
  String get mobileRecentTitle => _en ? 'Recent entries' : '最近条目';

  /// 今日没有任何条目。
  String get mobileTodayEmpty =>
      _en ? 'Nothing today yet — tap Add to write the first one.' : '今天还没有条目 —— 去「记一条」写第一条。';

  /// 「今日习惯」小节标题。
  String get mobileHabitTitle => _en ? 'Habits' : '今日习惯';

  /// 今日没有排程习惯。
  String get mobileHabitEmpty =>
      _en ? 'No habits scheduled today' : '今天没有排程习惯';

  /// 习惯打卡失败（带原因）。
  String mobileCheckinFailed(String error) =>
      _en ? 'Check-in failed: $error' : '打卡失败：$error';

  /// 习惯已打卡（用于提示）。
  String mobileCheckedIn(String name) => _en ? 'Checked in: $name' : '已打卡：$name';

  // --- 记录 -----------------------------------------------------------------

  /// 记录页标题。
  String get mobileRecordsTitle => _en ? 'Records' : '记录';

  /// 记录页副标题（说明数据窗口）。
  String get mobileRecordsSubtitle =>
      _en ? 'Entries from the last 30 days' : '近 30 天的真实条目';

  /// 记录页空态：窗口内一条都没有。
  String get mobileRecordsEmpty =>
      _en ? 'No entries in the last 30 days' : '近 30 天还没有条目';

  /// 搜索框提示。
  String get mobileRecordsSearchHint =>
      _en ? 'Search title or note' : '搜索标题或备注';

  /// 清除搜索按钮的语义标签。
  String get mobileRecordsSearchClear => _en ? 'Clear search' : '清除搜索';

  /// 记录页搜索框的无障碍标签（B60 T2）。
  ///
  /// 与 [mobileRecordsSearchHint] 刻意分开：hint 是输入提示，语义标签是读屏
  /// 软件报出的控件名；两者文案不同，测试才能分辨「标签真的挂上去了」。
  String get mobileRecordsSearchLabel => _en ? 'Search records' : '搜索记录';

  /// 记录页空态：有记录，但搜索 / 筛选没有匹配。
  ///
  /// 与 [mobileRecordsEmpty] 分开，是因为「本来就没有」和「被条件挡掉了」
  /// 对用户是两种完全不同的处境：前者该去记一条，后者该清条件。
  String get mobileRecordsNoMatch => _en
      ? 'No entries match the current search and filter'
      : '当前搜索 / 筛选没有匹配的记录';

  /// 状态筛选：全部。
  String get mobileFilterAll => _en ? 'All' : '全部';

  /// 状态筛选：待办（`PlanStatus.pending`）。
  String get mobileFilterPending => _en ? 'Pending' : '待办';

  /// 状态筛选：已完成（`PlanStatus.done`）。
  String get mobileFilterDone => _en ? 'Done' : '已完成';

  /// 状态筛选：已取消（`PlanStatus.cancelled`）。
  ///
  /// 文案必须与 [mobileStatusLabel] 的 `cancelled` 分支逐字相同：用户在今日页
  /// 看到「已取消」，到记录页筛选里必须能找到同名选项。
  String get mobileFilterDropped => _en ? 'Cancelled' : '已取消';

  // --- 条目详情 -------------------------------------------------------------

  /// 详情弹层标题。
  String get mobileEntrySheetTitle => _en ? 'Entry details' : '条目详情';

  /// 记录页「新增」入口（复用详情弹层的新增模式）。
  String get mobileEntryNew => _en ? 'New' : '新增';

  /// 新增模式下的弹层标题。
  String get mobileEntryNewTitle => _en ? 'New entry' : '新增条目';

  /// 标题输入框。
  String get mobileEntryTitleLabel => _en ? 'Title' : '标题';

  /// 备注输入框。
  String get mobileEntryDetailLabel => _en ? 'Note' : '备注';

  /// 保存按钮。
  String get mobileEntrySave => _en ? 'Save' : '保存';

  /// 标记完成。
  String get mobileEntryMarkDone => _en ? 'Mark done' : '标记完成';

  /// 标记已取消（`PlanStatus.cancelled`）。
  String get mobileEntryMarkDropped => _en ? 'Mark cancelled' : '标记已取消';

  /// 删除按钮。
  String get mobileEntryDelete => _en ? 'Delete' : '删除';

  /// 删除二次确认标题。
  String get mobileEntryDeleteTitle => _en ? 'Delete this entry?' : '删除这条记录？';

  /// 删除二次确认正文。
  String get mobileEntryDeleteBody => _en
      ? 'It will disappear from lists and will not count in stats.'
      : '删除后不会出现在列表里，也不参与统计。';

  /// 二次确认的取消。
  String get mobileEntryCancel => _en ? 'Cancel' : '取消';

  /// 删除成功提示。
  String get mobileEntryDeleted => _en ? 'Deleted' : '已删除';

  /// 标记状态成功提示（`label` 用当前状态文案）。
  String mobileEntryMarked(String label) =>
      _en ? 'Marked as $label' : '已标记为$label';

  /// 保存失败（带原因）。
  String mobileEntrySaveFailed(String error) =>
      _en ? 'Save failed: $error' : '保存失败：$error';

  /// 状态更新失败（带原因）。
  String mobileEntryStatusFailed(String error) =>
      _en ? 'Status update failed: $error' : '状态更新失败：$error';

  /// 删除失败（带原因）。
  String mobileEntryDeleteFailed(String error) =>
      _en ? 'Delete failed: $error' : '删除失败：$error';

  // --- 快速记一条 -----------------------------------------------------------

  /// 快速记录页标题。
  String get mobileCaptureTitle => _en ? 'Write one entry' : '快速记一条';

  /// 快速记录页副标题。
  String get mobileCaptureSubtitle => _en
      ? 'Saved straight to the database, then read back.'
      : '直接写进数据库，写完立刻回读。';

  /// 标题输入框。
  String get mobileCaptureHint => _en ? 'Title' : '标题';

  /// 内容输入框。
  String get mobileCaptureDetailHint => _en ? 'Detail (optional)' : '内容（可选）';

  /// 保存按钮。
  String get mobileCaptureSave => _en ? 'Save' : '记下';

  /// 保存中。
  String get mobileCaptureSaving => _en ? 'Saving…' : '正在写入…';

  /// 保存成功。
  String get mobileCaptureSaved => _en ? 'Saved' : '已记下';

  /// 标题为空。
  String get mobileCaptureEmptyTitle => _en ? 'Title is required' : '标题不能为空';

  /// 写入失败（带原因）。
  String mobileCaptureFailed(String error) =>
      _en ? 'Save failed: $error' : '写入失败：$error';

  /// 回读成功（证明「写进去了、又读回来了」）。
  String mobileCaptureReadBack(String title) =>
      _en ? 'Read back from DB: $title' : '已从数据库回读：$title';

  // --- 习惯管理（B61 T1） ----------------------------------------------------

  /// 今日页习惯小节的「管理习惯」入口。
  ///
  /// 刻意与 [mobileHabitManagerTitle]（弹层标题「习惯管理」）用不同字面量：
  /// 两者同字会让「弹层真的开了」在测试里无法分辨。
  String get mobileHabitManage => _en ? 'Manage' : '管理习惯';

  /// 习惯管理弹层标题。
  String get mobileHabitManagerTitle => _en ? 'Manage habits' : '习惯管理';

  /// 新增习惯按钮。
  String get mobileHabitNew => _en ? 'Add habit' : '新增习惯';

  /// 编辑某条习惯的按钮。
  String get mobileHabitEdit => _en ? 'Edit' : '编辑';

  /// 名称输入框。
  String get mobileHabitNameLabel => _en ? 'Name' : '名称';

  /// 说明输入框。
  String get mobileHabitDescriptionLabel =>
      _en ? 'Note (optional)' : '说明（可选）';

  /// 频率小节标题。
  String get mobileHabitFrequencyLabel => _en ? 'Frequency' : '频率';

  /// 次数输入框。
  String get mobileHabitTimesLabel => _en ? 'Times' : '次数';

  /// 频率单位：每天。
  String get mobileHabitUnitDay => _en ? 'Day' : '每天';

  /// 频率单位：每周。
  String get mobileHabitUnitWeek => _en ? 'Week' : '每周';

  /// 频率单位：每月。
  String get mobileHabitUnitMonth => _en ? 'Month' : '每月';

  /// 保存按钮。
  String get mobileHabitSave => _en ? 'Save' : '保存';

  /// 返回习惯列表。
  String get mobileHabitBack => _en ? 'Back to list' : '返回列表';

  /// 归档按钮。
  String get mobileHabitArchive => _en ? 'Archive' : '归档';

  /// 归档成功提示。
  String mobileHabitArchived(String name) =>
      _en ? 'Archived: $name' : '已归档：$name';

  /// 保存成功提示。
  String mobileHabitSaved(String name) => _en ? 'Saved: $name' : '已保存：$name';

  /// 名称为空：界面必须挡住，不写库。
  String get mobileHabitNameEmpty => _en ? 'Name is required' : '习惯名称不能为空';

  /// 只给频率单位不给次数：仓储的成对校验会拒，界面先挡。
  String get mobileHabitFrequencyIncomplete =>
      _en ? 'Frequency needs a count as well' : '选择了频率就必须填次数';

  /// 次数越界（上限按单位区分：天 24 / 周 7 / 月 31）。
  String mobileHabitTimesInvalid(int max) => _en
      ? 'Times must be an integer between 1 and $max'
      : '次数必须是 1 到 $max 之间的整数';

  /// 只给次数不给单位：同样挡在界面。
  String get mobileHabitUnitRequired =>
      _en ? 'Pick a frequency unit for the count' : '填了次数就必须选频率单位';

  /// 管理列表空态。
  String get mobileHabitManagerEmpty =>
      _en ? 'No habits yet — tap Add habit' : '还没有习惯 —— 点「新增习惯」建第一条';

  /// 保存习惯失败（带原因）。
  String mobileHabitSaveFailed(String error) =>
      _en ? 'Save habit failed: $error' : '保存习惯失败：$error';

  /// 归档失败（带原因）。
  String mobileHabitArchiveFailed(String error) =>
      _en ? 'Archive failed: $error' : '归档失败：$error';

  // --- 记录页自定义区间（B61 T2） --------------------------------------------

  /// 打开区间弹层的按钮。
  String get mobileRecordsRange => _en ? 'Range' : '区间';

  /// 区间弹层标题。
  String get mobileRecordsRangeTitle => _en ? 'Custom range' : '自定义区间';

  /// 开始日期输入框。
  String get mobileRecordsRangeStartLabel =>
      _en ? 'Start (YYYY-MM-DD)' : '开始日期（YYYY-MM-DD）';

  /// 结束日期输入框。
  String get mobileRecordsRangeEndLabel =>
      _en ? 'End (YYYY-MM-DD)' : '结束日期（YYYY-MM-DD）';

  /// 应用区间。
  String get mobileRecordsRangeApply => _en ? 'Apply' : '应用';

  /// 恢复默认近 30 天。
  String get mobileRecordsRangeReset =>
      _en ? 'Reset to last 30 days' : '恢复近 30 天';

  /// 预设 chip 文案（`days` = 含今天在内的天数）。
  String mobileRecordsRangePreset(int days) =>
      _en ? 'Last $days days' : '近 $days 天';

  /// 自定义区间生效后的副标题。
  String mobileRecordsRangeSubtitle(String start, String end) =>
      _en ? 'Entries from $start to $end' : '$start 至 $end 的条目';

  /// 自定义区间内没有条目。
  String mobileRecordsRangeEmpty(String start, String end) => _en
      ? 'No entries from $start to $end'
      : '$start 至 $end 没有条目';

  /// 起点晚于终点：不写状态、不关弹层。
  String get mobileRecordsRangeInvalidOrder => _en
      ? 'Start date cannot be later than end date'
      : '区间的开始日期不能晚于结束日期';

  /// 日期格式不合法。
  String get mobileRecordsRangeInvalidDate =>
      _en ? 'Dates must be YYYY-MM-DD' : '日期必须是 YYYY-MM-DD 格式';

  // --- 条目状态 -------------------------------------------------------------

  /// 计划条目状态文案（`PlanStatus.name` → 文案）。
  String mobileStatusLabel(String status) => switch (status) {
        'done' => _en ? 'Done' : '已完成',
        'cancelled' => _en ? 'Cancelled' : '已取消',
        'deferred' => _en ? 'Deferred' : '已顺延',
        _ => _en ? 'Pending' : '待办',
      };
}