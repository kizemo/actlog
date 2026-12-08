// apps/desktop/test/b45_mood_palette_test.dart
//
// B45 · D-45-e 判别性测试：心态页折线 `positiveMind` 改紫。
//
// 用户诉求：五条折线里 `positiveMind` 与 `efficiency` 最容易看混。
// 判据：
//   1. 五条线两两颜色不同（深浅两档都要成立）；
//   2. `positiveMind` 与 `efficiency` 的**色相差 ≥ 90°**（深浅两档都要成立）。
//
// 为什么只锁这一对：`fulfillment`(≈28°) 与 `selfEfficacy`(≈14°) 本来就接近，
// 本轮明确禁改那两色 ⇒ 不能写成「所有两两 ≥90°」，那会把既有配色判红。
//
// 判别性：把 `positiveMind` 改回蓝灰 `0xFF4A5A82`（≈228°）⇒ 它与
// `efficiency`(≈158°) 的差约 60° ⇒ 用例 2 红；两档写成同一个值 ⇒ 用例 1 仍绿
// 但「深浅可辨」的核对会红（见最后一组）。
import 'package:fluxlog/src/pages/mood_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 色相角（0–360）。
double _hue(Color color) => HSLColor.fromColor(color).hue;

/// 两个色相之间的最短角距（0–180）。
double _hueDelta(Color a, Color b) {
  final double raw = (_hue(a) - _hue(b)).abs();
  return raw > 180 ? 360 - raw : raw;
}

/// 名值对：档位名 + 该档色板。
const List<(String, Map<String, Color>)> _palettes =
    <(String, Map<String, Color>)>[
      ('浅色', moodCurvePaletteLight),
      ('深色', moodCurvePaletteDark),
    ];

void main() {
  for (final (String name, Map<String, Color> palette) in _palettes) {
    group('$name色板', () {
      test('五条线两两颜色不同', () {
        expect(palette, hasLength(5));
        final List<MapEntry<String, Color>> entries = palette.entries.toList();
        for (var i = 0; i < entries.length; i++) {
          for (var j = i + 1; j < entries.length; j++) {
            expect(
              entries[i].value,
              isNot(entries[j].value),
              reason:
                  '${entries[i].key} 与 ${entries[j].key} 同色 ⇒ 两条线重合',
            );
          }
        }
      });

      test('positiveMind 与 efficiency 色相差 ≥ 90°', () {
        final Color positiveMind = palette['positiveMind']!;
        final Color efficiency = palette['efficiency']!;
        final double delta = _hueDelta(positiveMind, efficiency);
        expect(
          delta,
          greaterThanOrEqualTo(90),
          reason:
              'positiveMind(${_hue(positiveMind).toStringAsFixed(1)}°) 与 '
              'efficiency(${_hue(efficiency).toStringAsFixed(1)}°) 只差 '
              '${delta.toStringAsFixed(1)}° ⇒ 用户仍会看混',
        );
      });
    });
  }

  test('深浅两档的 positiveMind 不是同一个值（深色纸面要提亮）', () {
    expect(
      moodCurvePaletteLight['positiveMind'],
      isNot(moodCurvePaletteDark['positiveMind']),
    );
    expect(
      _hueDelta(
        moodCurvePaletteLight['positiveMind']!,
        moodCurvePaletteDark['positiveMind']!,
      ),
      lessThan(15),
      reason: '同一维度在深浅两档应属同一色系，不该换色相',
    );
  });
}