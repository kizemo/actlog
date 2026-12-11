// =============================================================================
// B79 · 提醒调度器（PC 气泡 + 手机排期同步）
// =============================================================================
// 约束（派工书 §3.5 / §3.6）：
//
//  * 启动后立刻查一次、之后每分钟查一次 `dueAt(now)`；到点且勾了 PC 的条目走
//    `pc_notify.bubble`，**成功后**才 `markFired`；
//  * 同一条提醒不重复弹：`dueAt` 只返回 `last_fired_at IS NULL` 的行，已触发过的
//    天然不会再次进入 due 集合；进程内 `_fired` 集合只是兜底保险（`markFired`
//    未落库或失败时同一进程内不重弹）；
//  * 原生没实现时抛 `MissingPluginException`：捕获、`debugPrint`、不冒泡，并把
//    PC 通道标记为不可用（否则每分钟刷一行同样的错误）；
//  * 手机排期按「未来 7 天、enabled、未墓碑、notifyMobile=1」全量
//    `cancel` + `schedule`；**原生不读 DB**，窗口由这边算。
//
// 纯 Dart 可测：时钟、两个通道、平台判断全部可注入。
// =============================================================================

import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform;
import 'package:flutter/services.dart';

import '../notification_init.dart';
import 'plan_item_reminder.dart';
import 'reminder_time.dart';

/// 手机排期的窗口长度：未来 7 天。
const int kMobileScheduleWindowMs = 7 * 24 * 60 * 60 * 1000;

/// 计划条目提醒的进程内调度器。
class ReminderScheduler {
  /// 创建调度器。
  ///
  /// [pcChannel] / [mobileChannel] / [clock] / [isAndroid] / [pollInterval] 只
  /// 用于测试注入；生产路径全部走默认值。
  ReminderScheduler({
    required this.repos,
    this.pcChannel = kPcNotifyMethodChannel,
    this.mobileChannel = kNotificationMethodChannel,
    DateTime Function()? clock,
    bool? isAndroid,
    this.pollInterval = const Duration(minutes: 1),
  })  : _clock = clock ?? DateTime.now,
        _isAndroidOverride = isAndroid;

  /// 仓储集合（只用 `reminder` 与 `db`）。
  final FluxLogRepositories repos;

  final MethodChannel pcChannel;
  final MethodChannel mobileChannel;
  final DateTime Function() _clock;
  final bool? _isAndroidOverride;
  final Duration pollInterval;

  Timer? _timer;

  /// 本进程内已经弹过的提醒 id。
  final Set<String> _fired = <String>{};

  /// 原生 PC 通道缺失：整个进程内不再尝试（旧安装包 / 非桌面平台）。
  bool _pcUnavailable = false;

  /// 没查到时给的通知标题（语言中立，避免把 l10n 拖进纯 Dart 层）。
  static const String fallbackTitle = 'FluxLog';

  /// 只允许 uuid 形状的目标 id 拼进 SQL（`customSelect` 不接受命名变量时
  /// 的最后一道闸；实际值来自本库自增的 uuidV7，正常永远命中）。
  static final RegExp _safeId = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  bool get _isAndroid =>
      _isAndroidOverride ?? defaultTargetPlatform == TargetPlatform.android;

  /// 启动：挂变更回调 → 立刻查一次 → 起每分钟定时器 → 同步手机排期。
  Future<void> start() async {
    _timer?.cancel();
    bindReminderChangeCallback(onRemindersChanged);
    _timer = Timer.periodic(pollInterval, (_) {
      unawaited(tick());
    });
    await tick();
    await syncMobileSchedules();
  }

  /// 停止定时器并解绑变更回调。
  void stop() {
    _timer?.cancel();
    _timer = null;
    bindReminderChangeCallback(null);
  }

  /// 提醒增删改后的重排入口（由 `notifyReminderChanged` 触发）。
  void onRemindersChanged() {
    unawaited(syncMobileSchedules());
  }

  /// 查一次到期提醒。
  ///
  /// 只处理「勾了 PC + 当前不是 Android + 通道可用」的那部分；手机通知由原生
  /// 预先排好，这里不重复触发，也不替它 `markFired`。
  Future<void> tick() async {
    final int now = _clock().millisecondsSinceEpoch;
    final List<Reminder> due;
    try {
      due = await repos.reminder.dueAt(now);
    } on Object catch (error) {
      debugPrint('b79.reminder.due.error=$error');
      return;
    }
    for (final Reminder reminder in due) {
      if (_isAndroid || !reminder.notifyPc || _pcUnavailable) {
        continue;
      }
      if (_fired.contains(reminder.id)) {
        continue;
      }
      final String title = await _titleFor(reminder);
      String? reply;
      try {
        reply = await pcChannel.invokeMethod<String>(
          kPcNotifyBubbleMethod,
          <String, Object?>{
            'title': title,
            'body': hhmmOf(reminder.remindAt),
          },
        );
      } on MissingPluginException catch (error) {
        // 原生没实现（旧包 / 非 Windows）：本进程内不再重试，免得每分钟刷屏。
        _pcUnavailable = true;
        debugPrint('b79.reminder.pc.unavailable=$error');
        continue;
      } on Object catch (error) {
        // 原生走 `result->Error` 时这里表现为 `PlatformException`；同样不写库。
        debugPrint('b79.reminder.pc.error=${reminder.id} $error');
        continue;
      }
      if (reply != 'OK') {
        // B79 缺陷修复：原生只把**真正投递成功**的调用回成字面 "OK"
        // （失败回 `result->Error`；老实现把 "ERR:xxx" 当成功值回传）。
        // `null` / `"ERR:..."` / 其它任何值都判失败：不写 `last_fired_at`、
        // 不进 `_fired`，下一 tick 自然重试。
        debugPrint('b79.reminder.pc.failed=${reminder.id} reply=$reply');
        continue;
      }
      _fired.add(reminder.id);
      try {
        await repos.reminder.markFired(reminder.id, now);
      } on Object catch (error) {
        debugPrint('b79.reminder.mark.error=$error');
      }
    }
  }

  /// 把未来 7 天的手机提醒全量重排：先 `cancel` 再 `schedule`。
  ///
  /// 桌面端直接返回：**不碰**手机通道，桌面构建的行为必须零改动。
  Future<void> syncMobileSchedules() async {
    if (!_isAndroid) {
      return;
    }
    final int now = _clock().millisecondsSinceEpoch;
    final int until = now + kMobileScheduleWindowMs;
    final List<dynamic> rows;
    try {
      rows = await repos.db.customSelect(
        'SELECT r.id AS id, r.remind_at AS remind_at, p.title AS title '
        'FROM reminder r LEFT JOIN plan_item p ON p.id = r.target_id '
        'WHERE r.deleted_at IS NULL AND r.enabled = 1 '
        'AND r.notify_mobile = 1 AND r.remind_at > $now '
        'AND r.remind_at <= $until ORDER BY r.remind_at ASC',
      ).get();
    } on Object catch (error) {
      debugPrint('b79.reminder.mobile.query.error=$error');
      return;
    }
    for (final dynamic row in rows) {
      final String id = row.read<String>('id') as String;
      final int at = row.read<int>('remind_at') as int;
      final String raw = (row.read<String?>('title') as String?) ?? '';
      final String title = raw.trim().isEmpty ? fallbackTitle : raw.trim();
      await _sendMobile('cancel', <String, Object?>{'id': id});
      await _sendMobile('schedule', <String, Object?>{
        'id': id,
        'atMs': at,
        'title': title,
        'body': hhmmOf(at),
      });
    }
  }

  Future<void> _sendMobile(String method, Map<String, Object?> args) async {
    try {
      await mobileChannel.invokeMethod<String>(method, args);
    } on Object catch (error) {
      debugPrint('b79.reminder.mobile.$method.error=$error');
    }
  }

  Future<String> _titleFor(Reminder reminder) async {
    final String targetId = reminder.targetId;
    if (!_safeId.hasMatch(targetId)) {
      return fallbackTitle;
    }
    try {
      final List<dynamic> rows = await repos.db.customSelect(
        "SELECT title FROM plan_item WHERE id = '$targetId' LIMIT 1",
      ).get();
      if (rows.isEmpty) {
        return fallbackTitle;
      }
      final String? raw = rows.first.read<String?>('title') as String?;
      final String title = (raw ?? '').trim();
      return title.isEmpty ? fallbackTitle : title;
    } on Object catch (error) {
      debugPrint('b79.reminder.title.error=$error');
      return fallbackTitle;
    }
  }
}