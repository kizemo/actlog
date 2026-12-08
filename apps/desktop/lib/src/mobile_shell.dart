import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'l10n/app_localizations.dart';
import 'l10n/l10n_scope.dart';
import 'mobile/mobile_home.dart';
import 'providers.dart';
import 'theme/app_theme.dart';

// =============================================================================
// 移动壳（Android / iOS）
// =============================================================================
// 这个文件是「Android 冷启动」的落点，只有三条纪律：
//
//  1. **不 import `window_manager` / `tray_manager`**，也不 import
//     `desktop_shell.dart` —— 桌面插件在 Android 上没有平台实现，被调用即
//     `MissingPluginException`。这里连引用都不要有，杜绝「以后谁顺手加一句」。
//  2. 首屏挂 `MobileShellHome`（今日概览 / 记录 / 快速记一条三个 tab），数据
//     全部来自真实数据库；拿不到 `ProviderScope` 时降级到 `MobileShellOffline`，
//     降级态仍然只求可见、不崩。
//  3. 主题 / 文案仍然复用桌面那套（`AppTheme` + `L10nScope`），避免移动端自成
//     一份视觉体系；偏好（密度 / 强调色 / 明暗）照旧从
//     `currentPreferencesProvider` 读。
// =============================================================================

/// Android 应用私有数据目录（`getApplicationSupportDirectory()`）。
///
/// 为什么选 support 而不是 documents：support 目录是「应用私有、用户不可见」的
/// 语义，正好对应桌面版「业务数据放安装目录/ProgramData、不放用户资料夹」这条
/// 产品要求；documents 在 Android 上是用户可见资料夹，会把业务库暴露给文件管理器。
///
/// 只在 Android 上真正调用 `path_provider`：其它平台一律返回 `null`，保证桌面
/// 候选顺序与语义一字不改。取目录失败返回 `null`，让 [resolveDataDirectory]
/// 照旧把逐个候选的失败原因写进 notes 并抛 `StateError`（不吞掉根因）。
Future<String?> androidSupportDirectoryPath() async {
  if (!Platform.isAndroid) return null;
  try {
    final Directory dir = await getApplicationSupportDirectory();
    return dir.path;
  } on Object {
    return null;
  }
}

/// 移动壳根组件。
///
/// [language] 由 `main.dart` 在 `runApp` 之前从库里解析好（与桌面同一口径），
/// 这样首帧语言就是对的，不会先闪一下 zh 再切。
class MobileShellApp extends StatelessWidget {
  /// 创建移动壳根组件。
  const MobileShellApp({
    super.key,
    required this.language,
    this.textScale = 1.0,
    this.dataDirPath,
  });

  /// 首屏语言（启动时已从 `settings.locale` 解析）。
  final AppLanguage language;

  /// 全局字号缩放（1.0 = 100%）；非有限 / 非正数一律按 100% 处理。
  final double textScale;

  /// 数据目录绝对路径。展示出来是为了让真机截图可以直接证明「数据落在哪」，
  /// 也方便 V1 取帧核对（本棒不提供别的真机证据通道）。
  final String? dataDirPath;

  double get _scale => textScale.isFinite && textScale > 0 ? textScale : 1.0;

  @override
  Widget build(BuildContext context) {
    // 与 `FluxLogApp` 同一纪律：没有 `ProviderScope` 祖先时（widget 测试直接
    // pump 本组件）不能 `ref.watch`，否则整棵树崩在容器查找上。
    ProviderContainer? container;
    try {
      container = ProviderScope.containerOf(context, listen: false);
    } on Object {
      container = null;
    }
    if (container == null) {
      return _build(AppPreferences.defaults, hasProviders: false);
    }
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? child) =>
          _build(ref.watch(currentPreferencesProvider), hasProviders: true),
    );
  }

  Widget _build(AppPreferences prefs, {required bool hasProviders}) {
    final AppLocalizations t = AppLocalizations.forLanguage(language);
    return L10nScope(
      localizations: t,
      child: MaterialApp(
        title: t.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(prefs.density, accent: prefs.accent),
        darkTheme: AppTheme.dark(prefs.density, accent: prefs.accent),
        themeMode: prefs.themeMode,
        // 与桌面根组件同一处施加字号缩放，页面代码一律不感知。
        builder: (BuildContext context, Widget? child) {
          final media = MediaQuery.maybeOf(context) ?? const MediaQueryData();
          return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(_scale)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        // 生产路径（`main.dart` 已套 `ProviderScope`）走真实数据界面；widget
        // 测试裸 pump 本组件时没有容器，降级到不读 provider 的离线首屏。
        home: hasProviders
            ? MobileShellHome(dataDirPath: dataDirPath)
            : MobileShellOffline(dataDirPath: dataDirPath),
      ),
    );
  }
}