import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/app_tokens.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// B52 判别性测试：浅色档 `ColorScheme` 由 24 slot 扩到 **47 个现役 role**。
///
/// 被守的缺口（MERGE-NOTES D3 / TOKENS.md §8.7）：`_buildLight` 此前只钉 24 个
/// slot，另外 23 个（`primaryContainer` / `*Fixed*` / `inverseSurface` / `shadow` /
/// `scrim` / `surfaceTint` …）落 `ColorScheme.fromSeed` 的暖棕派生色 ⇒ 浅色档
/// 同时存在「墨色系」与「seed 暖棕系」两套色相。深色档早已 47 全钉，浅色档是
/// 唯一漏网的一档。
///
/// 覆盖矩阵 = 2 亮度 × 3 accent × 3 密度 = **18 组合**。
/// 本文件只断言纯主题对象，不 pump widget，因此不需要 `runAsync`。
void main() {
  const List<Brightness> brightnesses = <Brightness>[
    Brightness.light,
    Brightness.dark,
  ];

  ThemeTokens tokensFor(Brightness b, AppAccent a) => b == Brightness.light
      ? ThemeTokens.lightFor(a)
      : ThemeTokens.darkFor(a);

  ThemeData themeFor(Brightness b, AppAccent a, DensityProfile d) =>
      b == Brightness.light
      ? AppTheme.light(d, accent: a)
      : AppTheme.dark(d, accent: a);

  group('B52 · 18 组合 · 47 role 全表', () {
    for (final Brightness b in brightnesses) {
      for (final AppAccent a in AppAccent.values) {
        for (final DensityProfile d in DensityProfile.values) {
          test('${b.name} / ${a.name} / ${d.name}', () {
            final ThemeTokens t = tokensFor(b, a);
            final ThemeData theme = themeFor(b, a, d);
            final ColorScheme s = theme.colorScheme;

            // 亮度本身就是 47 个 role 之一（浅色档 B52 起显式钉死）。
            expect(s.brightness, b, reason: 'brightness 必须等于目标亮度');

            final Map<String, Color> actual = _actualColors(s);
            final Map<String, Color> expected = _expectedColors(b, t);

            expect(actual.length, 46, reason: '46 个颜色 role 一个都不能少');
            expect(
              actual.keys.toSet(),
              expected.keys.toSet(),
              reason: 'role 名集合必须与映射表一致',
            );

            for (final String role in _allColorRoles) {
              expect(
                actual[role],
                expected[role],
                reason: '${b.name}/${a.name}/${d.name}: $role 未按 TOKENS.md §8.7 钉死',
              );
            }

            // 3 个已废弃 role 刻意不设值：由已钉死的字段派生。
            // （不直接读 `background` / `surfaceVariant` —— 读它们会触发
            // `deprecated_member_use`，破逐字 `No issues found!` 门禁。）
            expect(_deprecatedRolesAreDerivable(s), isTrue);
          });
        }
      }
    }
  });

  test('B52 · 判别力：任何一个新的 copyWith 项被删掉，本测试必红', () {
    for (final AppAccent a in AppAccent.values) {
      final ThemeTokens t = ThemeTokens.lightFor(a);
      final ColorScheme oldScheme = _oldLightScheme(t);
      final ColorScheme newScheme = AppTheme.light(
        DensityProfile.comfortable,
        accent: a,
      ).colorScheme;

      final Map<String, Color> oldColors = _actualColors(oldScheme);
      final Map<String, Color> newColors = _actualColors(newScheme);

      final Set<String> equalRoles = <String>{};
      final Set<String> differingRoles = <String>{};
      for (final String role in _newlyPinnedRoles) {
        if (newColors[role] == oldColors[role]) {
          equalRoles.add(role);
        } else {
          differingRoles.add(role);
        }
      }
      (newScheme.brightness == oldScheme.brightness ? equalRoles : differingRoles)
          .add('brightness');

      // 实测口径：23 个新增 role 里只有 `brightness` 与旧口径同值
      // （`fromSeed(brightness: light)` 本就产出 `Brightness.light`）。
      // 注意 `surfaceTint` **不在**同值集合里：`fromSeed` 交的是动态主色
      // （`MaterialDynamicColors.primary`，tone 40 的暖棕），不是 seedColor 本身，
      // 与钉死的 `tokens.ink` 不同 —— 与派工书的先验预期相反，以实测为准。
      expect(equalRoles, _expectedEqualNewRoles, reason: '${a.name}: 同值集合变了');
      expect(differingRoles.length, 23 - _expectedEqualNewRoles.length);
      expect(
        differingRoles.length,
        22,
        reason: '${a.name}: 22 个新增 role 必须真的改变取值',
      );
    }
  });

  test('B52 · 浅色档：3 档 accent 必须产出 3 个不同的 47-role 签名', () {
    final Set<String> signatures = <String>{
      for (final AppAccent a in AppAccent.values)
        _signature(
          AppTheme.light(DensityProfile.comfortable, accent: a).colorScheme,
        ),
    };
    expect(signatures.length, 3, reason: 'accent 未改变色板 ⇒ 18 组合退化为 6');
  });

  test('B52 · 深色档：3 档 accent 签名同样必须相异（回归护栏）', () {
    final Set<String> signatures = <String>{
      for (final AppAccent a in AppAccent.values)
        _signature(
          AppTheme.dark(DensityProfile.comfortable, accent: a).colorScheme,
        ),
    };
    expect(signatures.length, 3, reason: '深色档 accent 退化');
  });

  test('B52 · 浅色档：spot-check 不得残留 seed 派生色', () {
    for (final AppAccent a in AppAccent.values) {
      final ThemeTokens t = ThemeTokens.lightFor(a);
      final ColorScheme seedScheme = ColorScheme.fromSeed(
        seedColor: t.ink,
        brightness: Brightness.light,
      );
      final ColorScheme newScheme = AppTheme.light(
        DensityProfile.comfortable,
        accent: a,
      ).colorScheme;

      final Map<String, Color> seedColors = _actualColors(seedScheme);
      final Map<String, Color> newColors = _actualColors(newScheme);

      for (final String role in _seedResidueSpotCheck) {
        expect(
          newColors[role],
          isNot(seedColors[role]),
          reason: '${a.name}: $role 仍是 fromSeed 派生色',
        );
      }
    }
  });
}

/// 46 个现役颜色 role（第 47 个是 [ColorScheme.brightness]，单独断言）。
const List<String> _allColorRoles = <String>[
  'primary',
  'onPrimary',
  'primaryContainer',
  'onPrimaryContainer',
  'primaryFixed',
  'primaryFixedDim',
  'onPrimaryFixed',
  'onPrimaryFixedVariant',
  'secondary',
  'onSecondary',
  'secondaryContainer',
  'onSecondaryContainer',
  'secondaryFixed',
  'secondaryFixedDim',
  'onSecondaryFixed',
  'onSecondaryFixedVariant',
  'tertiary',
  'onTertiary',
  'tertiaryContainer',
  'onTertiaryContainer',
  'tertiaryFixed',
  'tertiaryFixedDim',
  'onTertiaryFixed',
  'onTertiaryFixedVariant',
  'error',
  'onError',
  'errorContainer',
  'onErrorContainer',
  'surface',
  'onSurface',
  'onSurfaceVariant',
  'surfaceDim',
  'surfaceBright',
  'surfaceContainerLowest',
  'surfaceContainerLow',
  'surfaceContainer',
  'surfaceContainerHigh',
  'surfaceContainerHighest',
  'outline',
  'outlineVariant',
  'shadow',
  'scrim',
  'inverseSurface',
  'onInverseSurface',
  'inversePrimary',
  'surfaceTint',
];

/// B52 新增的 23 个 role（22 个颜色 + `brightness`）。
const List<String> _newlyPinnedRoles = <String>[
  'primaryContainer',
  'onPrimaryContainer',
  'primaryFixed',
  'primaryFixedDim',
  'onPrimaryFixed',
  'onPrimaryFixedVariant',
  'secondaryFixed',
  'secondaryFixedDim',
  'onSecondaryFixed',
  'onSecondaryFixedVariant',
  'tertiaryContainer',
  'onTertiaryContainer',
  'tertiaryFixed',
  'tertiaryFixedDim',
  'onTertiaryFixed',
  'onTertiaryFixedVariant',
  'shadow',
  'scrim',
  'inverseSurface',
  'onInverseSurface',
  'inversePrimary',
  'surfaceTint',
];

/// 实测：新增 role 中与旧口径（`fromSeed` + 24 slot）同值的只有亮度本身。
const Set<String> _expectedEqualNewRoles = <String>{'brightness'};

/// 显式 spot-check 名单：这些 role 旧版一定落 seed 派生色，读者一眼能看出意图。
const List<String> _seedResidueSpotCheck = <String>[
  'primaryContainer',
  'onPrimaryContainer',
  'primaryFixed',
  'primaryFixedDim',
  'tertiaryContainer',
  'inverseSurface',
  'onInverseSurface',
  'shadow',
  'scrim',
  'surfaceTint',
];

/// 47 个 role 的期望值：两档同一张映射表，仅 3 个亮度敏感底与 token 包不同。
Map<String, Color> _expectedColors(Brightness b, ThemeTokens t) {
  final bool isLight = b == Brightness.light;
  return <String, Color>{
    'primary': t.ink,
    'onPrimary': t.paper,
    'primaryContainer': t.inkWash,
    'onPrimaryContainer': t.ink,
    'primaryFixed': t.ink2,
    'primaryFixedDim': t.meta,
    'onPrimaryFixed': t.paper,
    'onPrimaryFixedVariant': t.ink2,
    'secondary': t.ink2,
    'onSecondary': t.paper,
    'secondaryContainer': t.inkWash,
    'onSecondaryContainer': t.ink,
    'secondaryFixed': t.ink2,
    'secondaryFixedDim': t.meta,
    'onSecondaryFixed': t.paper,
    'onSecondaryFixedVariant': t.ink2,
    'tertiary': t.ink2,
    'onTertiary': t.paper,
    'tertiaryContainer': t.inkWash,
    'onTertiaryContainer': t.ink,
    'tertiaryFixed': t.ink2,
    'tertiaryFixedDim': t.meta,
    'onTertiaryFixed': t.paper,
    'onTertiaryFixedVariant': t.ink2,
    'error': t.accentInk,
    'onError': t.paper,
    'errorContainer': t.accentWash,
    'onErrorContainer': t.accentInk,
    'surface': t.paper,
    'onSurface': t.ink,
    'onSurfaceVariant': t.meta,
    'surfaceDim': t.sunken,
    'surfaceBright': isLight ? t.paper : t.card,
    'surfaceContainerLowest': isLight ? t.paper : t.sunken,
    'surfaceContainerLow': t.card,
    'surfaceContainer': t.card,
    'surfaceContainerHigh': t.card,
    'surfaceContainerHighest': isLight ? t.sunken : t.card,
    'outline': t.hairStrong,
    'outlineVariant': t.hair,
    'shadow': t.shadowTint,
    'scrim': t.shadowTint,
    'inverseSurface': t.ink,
    'onInverseSurface': t.paper,
    'inversePrimary': t.paper,
    'surfaceTint': t.ink,
  };
}

/// 从 scheme 抽出同一套 46 个颜色 role，便于逐项对拍。
Map<String, Color> _actualColors(ColorScheme s) => <String, Color>{
  'primary': s.primary,
  'onPrimary': s.onPrimary,
  'primaryContainer': s.primaryContainer,
  'onPrimaryContainer': s.onPrimaryContainer,
  'primaryFixed': s.primaryFixed,
  'primaryFixedDim': s.primaryFixedDim,
  'onPrimaryFixed': s.onPrimaryFixed,
  'onPrimaryFixedVariant': s.onPrimaryFixedVariant,
  'secondary': s.secondary,
  'onSecondary': s.onSecondary,
  'secondaryContainer': s.secondaryContainer,
  'onSecondaryContainer': s.onSecondaryContainer,
  'secondaryFixed': s.secondaryFixed,
  'secondaryFixedDim': s.secondaryFixedDim,
  'onSecondaryFixed': s.onSecondaryFixed,
  'onSecondaryFixedVariant': s.onSecondaryFixedVariant,
  'tertiary': s.tertiary,
  'onTertiary': s.onTertiary,
  'tertiaryContainer': s.tertiaryContainer,
  'onTertiaryContainer': s.onTertiaryContainer,
  'tertiaryFixed': s.tertiaryFixed,
  'tertiaryFixedDim': s.tertiaryFixedDim,
  'onTertiaryFixed': s.onTertiaryFixed,
  'onTertiaryFixedVariant': s.onTertiaryFixedVariant,
  'error': s.error,
  'onError': s.onError,
  'errorContainer': s.errorContainer,
  'onErrorContainer': s.onErrorContainer,
  'surface': s.surface,
  'onSurface': s.onSurface,
  'onSurfaceVariant': s.onSurfaceVariant,
  'surfaceDim': s.surfaceDim,
  'surfaceBright': s.surfaceBright,
  'surfaceContainerLowest': s.surfaceContainerLowest,
  'surfaceContainerLow': s.surfaceContainerLow,
  'surfaceContainer': s.surfaceContainer,
  'surfaceContainerHigh': s.surfaceContainerHigh,
  'surfaceContainerHighest': s.surfaceContainerHighest,
  'outline': s.outline,
  'outlineVariant': s.outlineVariant,
  'shadow': s.shadow,
  'scrim': s.scrim,
  'inverseSurface': s.inverseSurface,
  'onInverseSurface': s.onInverseSurface,
  'inversePrimary': s.inversePrimary,
  'surfaceTint': s.surfaceTint,
};

/// 47-role 签名（含亮度），用于 accent 判别。
String _signature(ColorScheme s) {
  final Map<String, Color> colors = _actualColors(s);
  return <String>[
    s.brightness.name,
    for (final String role in _allColorRoles) colors[role].toString(),
  ].join('|');
}

/// B52 之前浅色档的装配：`fromSeed` + 只钉 24 个 slot。
///
/// 逐字复刻旧实现，用作「判别力」基准 —— 若实现回退到 24 slot，本基准与新实现
/// 同值，`differingRoles` 归零，测试 2 必红。
ColorScheme _oldLightScheme(ThemeTokens t) => ColorScheme.fromSeed(
  seedColor: t.ink,
  brightness: Brightness.light,
).copyWith(
  primary: t.ink,
  onPrimary: t.paper,
  secondary: t.ink2,
  onSecondary: t.paper,
  secondaryContainer: t.inkWash,
  onSecondaryContainer: t.ink,
  tertiary: t.ink2,
  onTertiary: t.paper,
  error: t.accentInk,
  onError: t.paper,
  errorContainer: t.accentWash,
  onErrorContainer: t.accentInk,
  surface: t.paper,
  onSurface: t.ink,
  onSurfaceVariant: t.meta,
  surfaceBright: t.paper,
  surfaceDim: t.sunken,
  surfaceContainerLowest: t.paper,
  surfaceContainerLow: t.card,
  surfaceContainer: t.card,
  surfaceContainerHigh: t.card,
  surfaceContainerHighest: t.sunken,
  outline: t.hairStrong,
  outlineVariant: t.hair,
);

/// 3 个已废弃 role 不设值 ⇒ 语义由已钉死字段派生（此处做间接一致性检查）。
bool _deprecatedRolesAreDerivable(ColorScheme s) =>
    s.surface != s.onSurface && s.surfaceContainerHighest != s.onSurface;