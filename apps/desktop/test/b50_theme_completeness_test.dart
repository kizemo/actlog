import 'package:fluxlog/src/theme/app_fonts.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/app_tokens.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// B50 判别性测试：主题「半套」缺口补全。
///
/// 覆盖矩阵 = 2 亮度 × 3 accent × 3 密度 = **18 组合**（b50-plan §4 硬要求）。
/// 本文件只断言纯主题对象，不 pump widget，因此不需要 `runAsync`。
///
/// 两道被守的缺口：
/// - **α**：`_buildLight` 只钉 2 个 `ThemeData` 字段，其余落 Flutter 默认
///   （`canvasColor = grey[50]`、`shadowColor = black`、`focus/hover = black@α`）；
/// - **β**：`_textTheme` 只接管 15 个 M3 role 中的 8 个，另 7 个落 Material
///   默认（Roboto 族 + 深色档近纯白）。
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

  group('B50 · 18 组合主题完整性', () {
    for (final Brightness b in brightnesses) {
      for (final AppAccent a in AppAccent.values) {
        for (final DensityProfile d in DensityProfile.values) {
          test('${b.name} / ${a.name} / ${d.name}', () {
            final ThemeTokens t = tokensFor(b, a);
            final ThemeData theme = themeFor(b, a, d);

            // 0) token 扩展确实按 accent 装进这一档主题（防 accent 错配）。
            expect(theme.extension<ThemeTokens>(), isNotNull);
            expect(theme.extension<ThemeTokens>()!.paper, t.paper);
            expect(theme.extension<ThemeTokens>()!.ink, t.ink);

            // 1) 底色组：浅色档此前落 grey[50] / black。
            expect(theme.canvasColor, t.paper, reason: 'canvasColor 必须 = paper');
            expect(theme.cardColor, t.card, reason: 'cardColor 必须 = card');
            expect(theme.scaffoldBackgroundColor, t.paper);
            expect(theme.secondaryHeaderColor, t.card);

            // 2) 线。
            expect(theme.dividerColor, t.hair);

            // 3) 主色三阶：一律落在墨色阶，不引入新色相。
            expect(theme.primaryColor, t.ink);
            expect(theme.primaryColorDark, t.ink2);
            expect(theme.primaryColorLight, t.ink);

            // 4) 状态层：ink@α，两档同公式（浅色档默认是 black@α，灰黑叠米纸偏脏）。
            expect(theme.focusColor, t.ink.withValues(alpha: 0.12));
            expect(theme.hoverColor, t.ink.withValues(alpha: 0.08));
            expect(theme.highlightColor, t.ink.withValues(alpha: 0.10));
            expect(theme.splashColor, t.ink.withValues(alpha: 0.12));

            // 5) 前景 / 边界。
            expect(theme.disabledColor, t.faint);
            expect(theme.hintColor, t.faint);
            expect(theme.unselectedWidgetColor, t.meta);
            expect(theme.shadowColor, t.shadowTint);

            // 6) 亮度一致性 + 深色档额外钉死的字段。
            if (b == Brightness.dark) {
              expect(theme.brightness, Brightness.dark);
              expect(theme.applyElevationOverlayColor, isTrue);
              expect(theme.iconTheme.color, t.meta);
              expect(theme.primaryIconTheme.color, t.ink);
              expect(theme.primaryTextTheme.bodyMedium!.color, t.ink);
            } else {
              expect(theme.brightness, Brightness.light);
            }

            // 7) 15 个 TextTheme role 全部接管（B50 前只有 8 个）。
            final TextTheme tt = theme.textTheme;
            final Map<String, TextStyle?> roles = <String, TextStyle?>{
              'displayLarge': tt.displayLarge,
              'displayMedium': tt.displayMedium,
              'displaySmall': tt.displaySmall,
              'headlineLarge': tt.headlineLarge,
              'headlineMedium': tt.headlineMedium,
              'headlineSmall': tt.headlineSmall,
              'titleLarge': tt.titleLarge,
              'titleMedium': tt.titleMedium,
              'titleSmall': tt.titleSmall,
              'bodyLarge': tt.bodyLarge,
              'bodyMedium': tt.bodyMedium,
              'bodySmall': tt.bodySmall,
              'labelLarge': tt.labelLarge,
              'labelMedium': tt.labelMedium,
              'labelSmall': tt.labelSmall,
            };
            expect(roles.length, 15);
            for (final MapEntry<String, TextStyle?> e in roles.entries) {
              expect(e.value, isNotNull, reason: '${e.key} 不可为 null');
            }

            // 7a) 标题族（display* / headline* / titleLarge）→ 衬线族 + ink。
            for (final TextStyle? s in <TextStyle?>[
              tt.displayLarge,
              tt.displayMedium,
              tt.displaySmall,
              tt.headlineLarge,
              tt.headlineMedium,
              tt.headlineSmall,
              tt.titleLarge,
            ]) {
              expect(s!.fontFamily, AppFonts.display);
              expect(s.fontFamilyFallback, AppFonts.displayFallback);
              expect(s.color, t.ink);
            }

            // 7b) 正文 / 小标题族 → 无衬线族 + ink。
            for (final TextStyle? s in <TextStyle?>[
              tt.bodyLarge,
              tt.bodyMedium,
              tt.bodySmall,
              tt.titleMedium,
              tt.titleSmall,
            ]) {
              expect(s!.fontFamily, AppFonts.body);
              expect(s.fontFamilyFallback, AppFonts.bodyFallback);
              expect(s.color, t.ink);
            }

            // 7c) 标签三档：meta / meta / faint。
            for (final TextStyle? s in <TextStyle?>[
              tt.labelLarge,
              tt.labelMedium,
              tt.labelSmall,
            ]) {
              expect(s!.fontFamily, AppFonts.body);
              expect(s.fontFamilyFallback, AppFonts.bodyFallback);
            }
            expect(tt.labelLarge!.color, t.meta);
            expect(tt.labelMedium!.color, t.meta);
            expect(tt.labelSmall!.color, t.faint);

            // 8) 无一 role 的字色落在纯黑 / 纯白（深色档默认近纯白是本缺口的一部分）。
            for (final TextStyle? s in roles.values) {
              expect(s!.color, isNot(const Color(0xFFFFFFFF)),
                  reason: '不允许纯白字色');
              expect(s.color, isNot(const Color(0xFF000000)),
                  reason: '不允许纯黑字色');
            }
          });
        }
      }
    }
  });

  test('B50 · 7 个新接管 role 只换族与色，字号 / 行高 / 字重 / 字距不动', () {
    for (final Brightness b in brightnesses) {
      final ThemeData theme = themeFor(b, AppAccent.ink, DensityProfile.comfortable);
      final TextTheme ref =
          ThemeData(useMaterial3: true, colorScheme: theme.colorScheme).textTheme;

      final List<(String, TextStyle?, TextStyle?)> pairs =
          <(String, TextStyle?, TextStyle?)>[
        ('displayLarge', theme.textTheme.displayLarge, ref.displayLarge),
        ('displayMedium', theme.textTheme.displayMedium, ref.displayMedium),
        ('displaySmall', theme.textTheme.displaySmall, ref.displaySmall),
        ('headlineLarge', theme.textTheme.headlineLarge, ref.headlineLarge),
        ('headlineMedium', theme.textTheme.headlineMedium, ref.headlineMedium),
        ('headlineSmall', theme.textTheme.headlineSmall, ref.headlineSmall),
        ('titleMedium', theme.textTheme.titleMedium, ref.titleMedium),
      ];

      for (final (String name, TextStyle? actual, TextStyle? base) in pairs) {
        expect(actual!.fontSize, base!.fontSize, reason: '$name 字号不得改（会改既有页面布局）');
        expect(actual.height, base.height, reason: '$name 行高不得改');
        expect(actual.fontWeight, base.fontWeight, reason: '$name 字重不得改');
        expect(actual.letterSpacing, base.letterSpacing, reason: '$name 字距不得改');
      }
    }
  });

  test('B50 · 三档 accent 必须真的改变 token（否则 18 组合退化为 6）', () {
    for (final Brightness b in brightnesses) {
      final Set<String> signatures = <String>{
        for (final AppAccent a in AppAccent.values)
          <String>[
            tokensFor(b, a).paper.toString(),
            tokensFor(b, a).card.toString(),
            tokensFor(b, a).sunken.toString(),
            tokensFor(b, a).ink.toString(),
            tokensFor(b, a).meta.toString(),
            tokensFor(b, a).hair.toString(),
            tokensFor(b, a).hairStrong.toString(),
            tokensFor(b, a).accent.toString(),
            tokensFor(b, a).accentInk.toString(),
            tokensFor(b, a).inkWash.toString(),
          ].join('|'),
      };
      expect(signatures.length, greaterThan(1),
          reason: '${b.name}: accent 未改变任何 token，组合退化');
    }
  });
}