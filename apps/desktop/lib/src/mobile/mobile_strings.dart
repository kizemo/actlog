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

  // --- 条目状态 -------------------------------------------------------------

  /// 计划条目状态文案（`PlanStatus.name` → 文案）。
  String mobileStatusLabel(String status) => switch (status) {
        'done' => _en ? 'Done' : '已完成',
        'cancelled' => _en ? 'Cancelled' : '已取消',
        'deferred' => _en ? 'Deferred' : '已顺延',
        _ => _en ? 'Pending' : '待办',
      };
}