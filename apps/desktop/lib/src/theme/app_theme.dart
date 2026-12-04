import 'package:flutter/material.dart';

import 'app_fonts.dart';
import 'app_tokens.dart';
import 'density_profile.dart';

/// B 版主题构建（浅色 / 深色两档）。
///
/// 刻意**不**设置 `cardTheme` / `dialogTheme` / `chipTheme`：
/// 这几个类的类型在 Flutter 3.47 的小版本间摇摆（`CardTheme` / `CardThemeData`），
/// 一旦写死会在升级时炸编译。卡片 / 芯片 / 弹层的外观一律在各自 widget
/// 里显式引用 [ThemeTokens]（`context.tokens.<字段>`）—— 这样 token 口径只有一处。
///
/// 两档的装配策略（Task 41；B52 起浅色档补齐到与深色档同口径）：
/// - **浅色**：`ColorScheme.fromSeed` 派生后把 **47 个现役 `ColorScheme` 字段
///   全部钉死**（B52 由 24 扩到 47，与深色档逐 role 同表，只换 token 包）；
///   `ThemeData` 的亮度敏感字段自 B50 起与深色档同组钉死（见 `_buildLight` 内注）。
///   唯一有意改变的默认渲染是 `hover/focus/highlight/splash` 由 `black@α`
///   改为 `ink@α`，以及 `canvasColor` 由 `grey[50]` 改为 `paper`；
/// - **深色**：47 个 `ColorScheme` 现役字段**全部钉死**（设计文档 §3.3），
///   再显式给定 `ThemeData` 的亮度敏感字段（§3.4）⇒ 不留任何 seed 派生的
///   「半深半浅」缺口。
///
/// 两档共同：
/// - 47 个 role 走**同一张映射表**（`TOKENS.md` §8.7），差别只有 token 包
///   （[ThemeTokens.lightFor] / [ThemeTokens.darkFor]）与 3 个亮度敏感底
///   （浅色 `surfaceBright` = `paper`、`surfaceContainerLowest` = `paper`、
///   `surfaceContainerHighest` = `sunken`；深色分别为 `card` / `sunken` / `card`）；
/// - 3 个已废弃的 `ColorScheme` 字段（`background` / `onBackground` /
///   `surfaceVariant`）**两档都不设值**，它们由已钉死的
///   `surface` / `onSurface` / `surfaceContainerHighest` 派生。
class AppTheme {
  const AppTheme._();

  /// 浅色档主题。
  ///
  /// [accent] 只换纸面与中性阶（见 [ThemeTokens.lightFor]）；
  /// 默认 [AppAccent.ink] 逐字节等于 B13 的渲染结果。
  static ThemeData light(
    DensityProfile density, {
    AppAccent accent = AppAccent.ink,
  }) => _buildLight(density, accent);

  /// 深色档主题（暖墨深褐，设计文档 §4 全表）。
  static ThemeData dark(
    DensityProfile density, {
    AppAccent accent = AppAccent.ink,
  }) => _buildDark(density, accent);

  static ThemeData _buildLight(DensityProfile density, AppAccent accent) {
    final ThemeTokens tokens = ThemeTokens.lightFor(accent);

    final scheme = ColorScheme.fromSeed(
      seedColor: tokens.ink,
      brightness: Brightness.light,
    ).copyWith(
      // 前 24 个 slot 是 Task 41 的钉死集合（色值与 B50 逐字节相同）。
      primary: tokens.ink,
      onPrimary: tokens.paper,
      secondary: tokens.ink2,
      onSecondary: tokens.paper,
      secondaryContainer: tokens.inkWash,
      onSecondaryContainer: tokens.ink,
      tertiary: tokens.ink2,
      onTertiary: tokens.paper,
      error: tokens.accentInk,
      onError: tokens.paper,
      errorContainer: tokens.accentWash,
      onErrorContainer: tokens.accentInk,
      surface: tokens.paper,
      onSurface: tokens.ink,
      onSurfaceVariant: tokens.meta,
      surfaceBright: tokens.paper,
      surfaceDim: tokens.sunken,
      surfaceContainerLowest: tokens.paper,
      surfaceContainerLow: tokens.card,
      surfaceContainer: tokens.card,
      surfaceContainerHigh: tokens.card,
      surfaceContainerHighest: tokens.sunken,
      outline: tokens.hairStrong,
      outlineVariant: tokens.hair,
      // 以下 23 个 slot 是 B52 补齐：与深色档同一张映射表，只是 token 包不同。
      // 曾经漏掉的后果：`primaryContainer` / `primaryFixed*` 等落 seed 派生色，
      // 浅色档出现「墨色系 + seed 暖棕」两套色相（TOKENS.md §8.7 / MERGE-NOTES D3）。
      brightness: Brightness.light,
      primaryContainer: tokens.inkWash,
      onPrimaryContainer: tokens.ink,
      primaryFixed: tokens.ink2,
      primaryFixedDim: tokens.meta,
      onPrimaryFixed: tokens.paper,
      onPrimaryFixedVariant: tokens.ink2,
      secondaryFixed: tokens.ink2,
      secondaryFixedDim: tokens.meta,
      onSecondaryFixed: tokens.paper,
      onSecondaryFixedVariant: tokens.ink2,
      tertiaryContainer: tokens.inkWash,
      onTertiaryContainer: tokens.ink,
      tertiaryFixed: tokens.ink2,
      tertiaryFixedDim: tokens.meta,
      onTertiaryFixed: tokens.paper,
      onTertiaryFixedVariant: tokens.ink2,
      shadow: tokens.shadowTint,
      scrim: tokens.shadowTint,
      inverseSurface: tokens.ink,
      onInverseSurface: tokens.paper,
      inversePrimary: tokens.paper,
      surfaceTint: tokens.ink,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    return base.copyWith(
      textTheme: _textTheme(base.textTheme, density, tokens),
      // --- 底色 ---
      canvasColor: tokens.paper,
      cardColor: tokens.card,
      scaffoldBackgroundColor: tokens.paper,
      secondaryHeaderColor: tokens.card,
      // --- 线 ---
      dividerColor: tokens.hair,
      // --- 主色三阶（M2 遗留字段：一律落在墨色阶上，不引入新色相）---
      primaryColor: tokens.ink,
      primaryColorDark: tokens.ink2,
      primaryColorLight: tokens.ink,
      // --- 状态层：M3 语义 = `onSurface` @ 低 alpha，故用 `ink` 派生 ---
      // 与深色档同公式（`ink` 而非 `black`）：Flutter 默认给浅色档派
      // `black @ 0.12 / 0.04`，灰黑叠在米纸上偏脏，且与 TOKENS §5「hover = ink-wash 洗底」
      // 口径不一致。此处是全批唯一有意改变浅色档默认渲染的落点。
      focusColor: tokens.ink.withValues(alpha: 0.12),
      hoverColor: tokens.ink.withValues(alpha: 0.08),
      highlightColor: tokens.ink.withValues(alpha: 0.10),
      splashColor: tokens.ink.withValues(alpha: 0.12),
      // --- 前景 / 边界 ---
      disabledColor: tokens.faint,
      hintColor: tokens.faint,
      unselectedWidgetColor: tokens.meta,
      shadowColor: tokens.shadowTint,
      // NOTE(B50): 以下三组**刻意不在浅色档设值**，理由写死在此以免后人误补：
      // · `iconTheme` / `primaryIconTheme`：浅色档 Material 默认已是深字压浅底，
      //   改钉 `meta` 会把全应用图标统一调淡（可见回归），且设计文档未规定浅色图标色；
      // · `primaryTextTheme`：浅色档主色 = `ink`（深底），默认白色系正文字色本就正确，
      //   照抄深色档的 `ink` 会让主色面上的文字不可读；
      // · `applyElevationOverlayColor`：仅在深色档生效，浅色档设值无语义。
      extensions: <ThemeExtension<dynamic>>[tokens],
    );
  }

  static ThemeData _buildDark(DensityProfile density, AppAccent accent) {
    final ThemeTokens tokens = ThemeTokens.darkFor(accent);

    // 47 个现役字段逐条落地（设计文档 §3.3 左 24 + 右 23 = 47）。
    final scheme = ColorScheme.fromSeed(
      seedColor: tokens.ink,
      brightness: Brightness.dark,
    ).copyWith(
      brightness: Brightness.dark,
      primary: tokens.ink,
      onPrimary: tokens.paper,
      primaryContainer: tokens.inkWash,
      onPrimaryContainer: tokens.ink,
      primaryFixed: tokens.ink2,
      primaryFixedDim: tokens.meta,
      onPrimaryFixed: tokens.paper,
      onPrimaryFixedVariant: tokens.ink2,
      secondary: tokens.ink2,
      onSecondary: tokens.paper,
      secondaryContainer: tokens.inkWash,
      onSecondaryContainer: tokens.ink,
      secondaryFixed: tokens.ink2,
      secondaryFixedDim: tokens.meta,
      onSecondaryFixed: tokens.paper,
      onSecondaryFixedVariant: tokens.ink2,
      tertiary: tokens.ink2,
      onTertiary: tokens.paper,
      tertiaryContainer: tokens.inkWash,
      onTertiaryContainer: tokens.ink,
      tertiaryFixed: tokens.ink2,
      tertiaryFixedDim: tokens.meta,
      onTertiaryFixed: tokens.paper,
      onTertiaryFixedVariant: tokens.ink2,
      error: tokens.accentInk,
      onError: tokens.paper,
      errorContainer: tokens.accentWash,
      onErrorContainer: tokens.accentInk,
      surface: tokens.paper,
      onSurface: tokens.ink,
      onSurfaceVariant: tokens.meta,
      surfaceDim: tokens.sunken,
      surfaceBright: tokens.card,
      surfaceContainerLowest: tokens.sunken,
      surfaceContainerLow: tokens.card,
      surfaceContainer: tokens.card,
      surfaceContainerHigh: tokens.card,
      surfaceContainerHighest: tokens.card,
      outline: tokens.hairStrong,
      outlineVariant: tokens.hair,
      shadow: tokens.shadowTint,
      scrim: tokens.shadowTint,
      inverseSurface: tokens.ink,
      onInverseSurface: tokens.paper,
      inversePrimary: tokens.paper,
      surfaceTint: tokens.ink,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    return base.copyWith(
      textTheme: _textTheme(base.textTheme, density, tokens),
      primaryTextTheme: base.primaryTextTheme.apply(
        bodyColor: tokens.ink,
        displayColor: tokens.ink,
      ),
      iconTheme: base.iconTheme.copyWith(color: tokens.meta),
      primaryIconTheme: IconThemeData(color: tokens.ink),
      applyElevationOverlayColor: true,
      // --- 底色 ---
      canvasColor: tokens.paper,
      cardColor: tokens.card,
      scaffoldBackgroundColor: tokens.paper,
      secondaryHeaderColor: tokens.card,
      // --- 线 ---
      dividerColor: tokens.hair,
      // NOTE(Task41-W0): 派工书 §5.3 / 设计文档 §3.4 要求显式钉 `dialogBackgroundColor`
      // 与 `indicatorColor`，但本机 SDK（3.47.9）对这两个 **`copyWith` 参数**标了
      // `@Deprecated`（`theme_data.dart:1592` v3.27 / `:1597` v3.28），设值即触发
      // `deprecated_member_use`（info 级）⇒ 破「逐字 `No issues found!`」硬门禁（已实测：
      // 2 issues found）。二者语义均已由**已钉死**字段派生，不会半深半浅：
      // · 弹层底 = `colorScheme.surfaceContainerHigh` = `card`（已钉）；
      // · Tab 指示器 = `colorScheme.primary` = `ink`（已钉）。
      // 替代方案（`DialogThemeData` / `TabBarThemeData`）又撞 §5.4「不设 dialogTheme」禁令，
      // 故不设值 —— 此为与派工书的有据偏离。
      // --- 主色三阶（M2 遗留字段：一律落在墨色阶上，不引入新色相）---
      primaryColor: tokens.ink,
      primaryColorDark: tokens.ink2,
      primaryColorLight: tokens.ink,
      // --- 状态层：M3 语义 = `onSurface` @ 低 alpha，故用 `ink` 派生 ---
      focusColor: tokens.ink.withValues(alpha: 0.12),
      hoverColor: tokens.ink.withValues(alpha: 0.08),
      highlightColor: tokens.ink.withValues(alpha: 0.10),
      splashColor: tokens.ink.withValues(alpha: 0.12),
      // --- 前景 / 边界 ---
      disabledColor: tokens.faint,
      hintColor: tokens.faint,
      unselectedWidgetColor: tokens.meta,
      shadowColor: tokens.shadowTint,
      extensions: <ThemeExtension<dynamic>>[tokens],
    );
  }

  /// 15 个 TextTheme 角色（M3 全量，两档共用同一装配逻辑）。
  static TextTheme _textTheme(
    TextTheme base,
    DensityProfile density,
    ThemeTokens tokens,
  ) {
    return base.copyWith(
      bodyLarge: TextStyle(
        fontSize: density.bodySize,
        height: density.lineHeight,
        color: tokens.ink,
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
      ),
      bodyMedium: TextStyle(
        fontSize: density.bodySize,
        height: density.lineHeight,
        color: tokens.ink,
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
      ),
      bodySmall: TextStyle(
        fontSize: density.bodySize,
        height: density.lineHeight,
        color: tokens.ink,
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
      ),
      labelLarge: TextStyle(
        fontSize: density.labelSize,
        height: 1.3,
        color: tokens.meta,
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
      ),
      labelMedium: TextStyle(
        fontSize: density.labelSize,
        height: 1.3,
        color: tokens.meta,
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
      ),
      labelSmall: TextStyle(
        fontSize: density.labelSize,
        height: 1.3,
        color: tokens.faint,
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
      ),
      titleLarge: TextStyle(
        fontSize: density.h2Size,
        height: 1.3,
        color: tokens.ink,
        fontFamily: AppFonts.display,
        fontFamilyFallback: AppFonts.displayFallback,
      ),
      titleSmall: TextStyle(
        fontSize: density.labelSize,
        height: 1.3,
        color: tokens.ink,
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
      ),
      // --- 以下 7 个 role 是本批（B50）补全：此前落到 Material 默认 ---
      // 只接管**字族与字色**，字号/行高/字距一律继承 `base` 的 Material 原值：
      // 这 7 个 role 有活 widget 消费（`headlineMedium` → `goal_blueprint_band.dart:83`，
      // `titleMedium` → `habit_manager_page.dart:542` / `goal_brand_panel.dart:918`），
      // 改字号会改变既有页面布局 ⇒ 越界。族/色则必须接管，否则 Roboto 与
      // 深色档近纯白会漏进 B 版设计语言（TOKENS §1 的暖墨 + 衬线标题）。
      displayLarge: base.displayLarge?.copyWith(
        color: tokens.ink,
        fontFamily: AppFonts.display,
        fontFamilyFallback: AppFonts.displayFallback,
      ),
      displayMedium: base.displayMedium?.copyWith(
        color: tokens.ink,
        fontFamily: AppFonts.display,
        fontFamilyFallback: AppFonts.displayFallback,
      ),
      displaySmall: base.displaySmall?.copyWith(
        color: tokens.ink,
        fontFamily: AppFonts.display,
        fontFamilyFallback: AppFonts.displayFallback,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        color: tokens.ink,
        fontFamily: AppFonts.display,
        fontFamilyFallback: AppFonts.displayFallback,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        color: tokens.ink,
        fontFamily: AppFonts.display,
        fontFamilyFallback: AppFonts.displayFallback,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        color: tokens.ink,
        fontFamily: AppFonts.display,
        fontFamilyFallback: AppFonts.displayFallback,
      ),
      titleMedium: base.titleMedium?.copyWith(
        color: tokens.ink,
        fontFamily: AppFonts.body,
        fontFamilyFallback: AppFonts.bodyFallback,
      ),
    );
  }
}
