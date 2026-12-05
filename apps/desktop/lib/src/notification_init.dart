import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform;
import 'package:flutter/services.dart';

// =============================================================================
// 本地通知初始化（W2）
// =============================================================================
// 纪律：
//
//  1. **不引第三方插件**：`flutter_local_notifications` 会把 Windows 平台代码
//     带进构建，威胁「桌面零改动」。这里只用 `MethodChannel` + 原生实现。
//  2. **非 Android 平台彻底 no-op**：连通道都不碰，也不打印契约行 —— 桌面端
//     行为必须零改动。
//  3. 通知失败不能拖垮启动：异常一律归一为 `denied` 并另打一行错误日志。
// =============================================================================

/// 通知权限的归一化结果。
///
/// Android 13+ 才有 `POST_NOTIFICATIONS` 运行时权限；13 以下没有该权限，渠道
/// 建好、通知发得出去即算 `granted`。原生侧负责把这层版本差异压平成两个值。
enum NotificationPermission {
  /// 权限已授予（含 Android 13 以下的隐式授予），通知已发出。
  granted,

  /// 权限被拒或原生调用失败：渠道仍可能已建好，但通知发不出去。
  denied,
}

/// 通知桥的通道名，必须与 `MainActivity.kt` 里的常量逐字一致。
const String kNotificationChannelName = 'com.practilog.actlog/notify';

/// 原生通知桥。
const MethodChannel kNotificationMethodChannel = MethodChannel(
  kNotificationChannelName,
);

/// 生成契约行：`b58.notify.init=OK permission=granted|denied`。
String notificationInitLine(NotificationPermission permission) =>
    'b58.notify.init=OK permission=${permission.name}';

/// 在 Android 上初始化本地通知：建渠道 → 申请权限 → 发一条中文通知。
///
/// 返回 `null` 表示**当前平台不是 Android**（什么都没做）；返回
/// [NotificationPermission] 表示原生调用已走完，调用方据此打印契约行。
///
/// [isAndroid] 与 [channel] 只用于测试注入；生产路径不传，走真实平台判断与
/// 真实通道。
Future<NotificationPermission?> initNotifications({
  bool? isAndroid,
  MethodChannel channel = kNotificationMethodChannel,
}) async {
  final bool android =
      isAndroid ?? defaultTargetPlatform == TargetPlatform.android;
  if (!android) return null;

  try {
    // 原生 `init` 内部完成：建 channel → 需要时 `requestPermissions` →
    // 拿到结果后发通知 → `result.success("granted"|"denied")`。
    final String? raw = await channel.invokeMethod<String>('init');
    return raw == 'granted'
        ? NotificationPermission.granted
        : NotificationPermission.denied;
  } on MissingPluginException catch (e) {
    _logNotifyError(e);
    return NotificationPermission.denied;
  } on PlatformException catch (e) {
    _logNotifyError(e);
    return NotificationPermission.denied;
  } on Object catch (e) {
    _logNotifyError(e);
    return NotificationPermission.denied;
  }
}

/// 原生调用失败时单独打一行，避免和契约行混在一起被误读成成功。
void _logNotifyError(Object error) {
  debugPrint('b58.notify.error=$error');
}