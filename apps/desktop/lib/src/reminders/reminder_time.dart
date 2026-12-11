// =============================================================================
// B79 · 提醒时刻折算
// =============================================================================
// `reminder.remind_at` 存 epoch 毫秒（见 `ReminderRepository`）。排期时手上只有
// 「日期字符串 + 当天第几分钟」，这里把两者合成一个本地时间戳，避免调用方各写
// 一遍 `DateTime(...)`（那是三个入口 × 两份时区口径的经典分歧点）。
// =============================================================================

/// 把「`YYYY-MM-DD` + 当天第几分钟」折算成 epoch 毫秒。
///
/// [startMinute] 为 `null` 时返回 `null` —— 没有开始时刻就没有提醒时刻，调用方
/// 据此呈现「不可设置提醒」，而不是拿 0 点凑一个。
///
/// 解析失败（日期串不合法）同样返回 `null`：提醒是锦上添花，不该让一个坏日期
/// 把「添加到计划」整条路径炸掉。
int? remindAtMillis({required String date, int? startMinute}) {
  if (startMinute == null) {
    return null;
  }
  final DateTime? day = DateTime.tryParse(date);
  if (day == null) {
    return null;
  }
  return DateTime(
    day.year,
    day.month,
    day.day,
    0,
    startMinute,
  ).millisecondsSinceEpoch;
}

/// 把 epoch 毫秒格式化成 `HH:mm`（本地时区）。
///
/// 只用于通知正文：正文必须与语言无关，否则纯 Dart 的调度器就得反向依赖 l10n。
String hhmmOf(int millis) {
  final DateTime at = DateTime.fromMillisecondsSinceEpoch(millis);
  final String hh = at.hour.toString().padLeft(2, '0');
  final String mm = at.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}