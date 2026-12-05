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
      _en ? 'Entries from the last 7 days' : '近 7 天的真实条目';

  /// 记录页空态。
  String get mobileRecordsEmpty =>
      _en ? 'No entries in the last 7 days' : '近 7 天还没有条目';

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