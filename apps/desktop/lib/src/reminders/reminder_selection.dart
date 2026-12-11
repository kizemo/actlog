// =============================================================================
// B79 · 计划条目提醒的通道选择
// =============================================================================
// 只描述「用户勾了哪几个通道」，不含时刻、不含落库。
// 时刻由 [remindAtMillis] 折算，落库由 `savePlanItemReminder` 负责 —— 这样
// 弹窗、今日页、时间轴三个入口共用同一份值对象，不会各自长出一套字段。
// =============================================================================

/// 一次提醒要走的通道。
///
/// 两个通道都可独立勾选：PC 走右下角气泡（`pc_notify`），手机走 Android 本地
/// 通知（`notify` 的 `schedule`）。默认两个都不勾 —— 「添加到计划」不该默认
/// 给用户加噪音。
class ReminderSelection {
  /// 创建选择值。
  const ReminderSelection({this.notifyPc = false, this.notifyMobile = false});

  /// 一个通道都不勾。
  static const ReminderSelection none = ReminderSelection();

  /// 是否弹 PC 右下角气泡。
  final bool notifyPc;

  /// 是否排 Android 本地通知。
  final bool notifyMobile;

  /// 是否勾了至少一个通道。
  bool get any => notifyPc || notifyMobile;

  /// 复制并覆盖指定通道。
  ReminderSelection copyWith({bool? notifyPc, bool? notifyMobile}) {
    return ReminderSelection(
      notifyPc: notifyPc ?? this.notifyPc,
      notifyMobile: notifyMobile ?? this.notifyMobile,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ReminderSelection &&
        other.notifyPc == notifyPc &&
        other.notifyMobile == notifyMobile;
  }

  @override
  int get hashCode => Object.hash(notifyPc, notifyMobile);

  @override
  String toString() =>
      'ReminderSelection(pc: $notifyPc, mobile: $notifyMobile)';
}