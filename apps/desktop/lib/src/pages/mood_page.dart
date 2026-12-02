import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers.dart';
import '../providers_p1.dart';
import '../theme/app_fonts.dart';
import '../theme/app_tokens.dart';

/// 心态页（B43 / C7）。
///
/// 口径**只认** `packages\core_data\lib\src\mood_dimensions.dart` 的 3 + 2 结构
/// （[moodDimensionDefs]：[MoodPeriod.day] 三维在前、[MoodPeriod.week] 两维在后），
/// 不碰 `core_domain` 的 8 维 `MoodDimension` 枚举当作展示口径 ——
/// 那 8 维只是「主存列」，3+2 才是给人看的分组。
///
/// 本页是壳内**内容体**，不自建 `Scaffold`：滚动由 `LedgerPaper` 负责。
/// 写入仍归今日页的 `MoodSection`（唯一写入面），本页只读 —— 不造第二个
/// 心态数据源，也不造第二个写入面。
///
/// Key 契约：
/// - `mood-page`（页面根，保留）
/// - `mood-page-dim-<key>`（每个维度卡片）
/// - `mood-page-average`（均分）
/// - `mood-page-note`（备注内容）
class MoodPage extends ConsumerWidget {
  /// 创建心态页。
  const MoodPage({super.key});

  /// 曲线窗口（天）。
  static const int historyDays = 30;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeTokens tokens = context.tokens;
    final AppLocalizations t = ref.watch(appLocalizationsProvider);
    final AsyncValue<DayLogData?> logAsync = ref.watch(dayLogProvider);
    final AsyncValue<List<MoodDayPoint>> history =
        ref.watch(moodHistoryProvider(historyDays));

    return Material(
      type: MaterialType.transparency,
      child: Column(
        key: const ValueKey<String>('mood-page'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            t.moodPageTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontFamily: AppFonts.body,
              fontFamilyFallback: AppFonts.bodyFallback,
              color: tokens.ink,
            ),
          ),
          const SizedBox(height: AppTokens.gapSec),
          logAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (Object error, StackTrace stack) => Text(
              '$error',
              style: TextStyle(
                fontFamily: AppFonts.body,
                fontFamilyFallback: AppFonts.bodyFallback,
                fontSize: 12,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            data: (DayLogData? log) => log == null
                ? Text(
                    t.moodPageCurveEmpty,
                    key: const ValueKey<String>('mood-page-empty'),
                    style: _metaStyle(tokens),
                  )
                : _MoodBody(log: log, t: t, tokens: tokens),
          ),
          const SizedBox(height: AppTokens.gapCard),
          _CurveSection(history: history, t: t, tokens: tokens),
        ],
      ),
    );
  }
}

/// 正文：3+2 维度 + 汇总 + 备注。
class _MoodBody extends ConsumerWidget {
  const _MoodBody({required this.log, required this.t, required this.tokens});

  final DayLogData log;
  final AppLocalizations t;
  final ThemeTokens tokens;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 单一口径：直接复用今日页同一个 `moodProvider`，不另算一套。
    final MoodSummary summary = ref.watch(moodProvider(log));
    final int ratedCount = summary.scores.length;
    final double? average = ratedCount == 0
        ? null
        : summary.scores.values.fold<int>(0, (int a, int b) => a + b) /
              ratedCount;

    final List<MoodDimensionDef> daily = moodDimensionDefs
        .where((MoodDimensionDef d) => d.period == MoodPeriod.day)
        .toList(growable: false);
    final List<MoodDimensionDef> weekly = moodDimensionDefs
        .where((MoodDimensionDef d) => d.period == MoodPeriod.week)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _GroupHeader(text: t.moodPageDailyGroup, tokens: tokens),
        const SizedBox(height: 8),
        _DimensionGrid(defs: daily, summary: summary, tokens: tokens),
        const SizedBox(height: AppTokens.gapSec),
        _GroupHeader(text: t.moodPageWeeklyGroup, tokens: tokens),
        const SizedBox(height: 8),
        _DimensionGrid(defs: weekly, summary: summary, tokens: tokens),
        const SizedBox(height: AppTokens.gapSec),
        Row(
          children: <Widget>[
            Text(
              '${t.moodPageRatedCount} $ratedCount/${moodDimensionDefs.length}',
              key: const ValueKey<String>('mood-page-rated-count'),
              style: _metaStyle(tokens),
            ),
            const Spacer(),
            Text(
              average == null
                  ? '—'
                  : '${t.moodPageAverage} ${average.toStringAsFixed(1)}',
              key: const ValueKey<String>('mood-page-average'),
              style: TextStyle(
                fontFamily: AppFonts.mono,
                fontFamilyFallback: AppFonts.bodyFallback,
                fontSize: 12,
                height: 1.4,
                color: tokens.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.gapSec),
        Text(
          t.moodPageNote,
          style: TextStyle(
            fontFamily: AppFonts.body,
            fontFamilyFallback: AppFonts.bodyFallback,
            fontSize: 11,
            height: 1.4,
            color: tokens.faint,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          log.moodNote.trim().isEmpty ? '—' : log.moodNote,
          key: const ValueKey<String>('mood-page-note'),
          style: TextStyle(
            fontFamily: AppFonts.body,
            fontFamilyFallback: AppFonts.bodyFallback,
            fontSize: 13,
            height: 1.6,
            color: tokens.ink2,
          ),
        ),
      ],
    );
  }
}

/// 一个分组（每日 / 每周）的小标题。
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.text, required this.tokens});

  final String text;
  final ThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(width: 3, height: 12, color: tokens.accent),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontFamily: AppFonts.body,
            fontFamilyFallback: AppFonts.bodyFallback,
            fontSize: 12,
            height: 1.4,
            color: tokens.ink2,
          ),
        ),
      ],
    );
  }
}

/// 维度卡片网格。
class _DimensionGrid extends StatelessWidget {
  const _DimensionGrid({
    required this.defs,
    required this.summary,
    required this.tokens,
  });

  final List<MoodDimensionDef> defs;
  final MoodSummary summary;
  final ThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final MoodDimensionDef def in defs)
          _DimensionCard(
            def: def,
            score: summary.scores[def.primary],
            tokens: tokens,
          ),
      ],
    );
  }
}

/// 单个维度卡片：名称 + 说明 + 分数点阵。
class _DimensionCard extends StatelessWidget {
  const _DimensionCard({
    required this.def,
    required this.score,
    required this.tokens,
  });

  final MoodDimensionDef def;
  final int? score;
  final ThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    final int? value = score;
    return Container(
      key: ValueKey<String>('mood-page-dim-${def.key}'),
      width: 190,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: tokens.paper,
        border: Border.all(color: tokens.hairStrong),
        borderRadius: BorderRadius.circular(AppTokens.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  def.label,
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    fontFamilyFallback: AppFonts.bodyFallback,
                    fontSize: 13,
                    height: 1.4,
                    color: tokens.ink,
                  ),
                ),
              ),
              Text(
                value == null ? '—' : '$value',
                style: TextStyle(
                  fontFamily: AppFonts.mono,
                  fontFamilyFallback: AppFonts.bodyFallback,
                  fontSize: 12,
                  height: 1.4,
                  color: value == null ? tokens.faint : tokens.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // 1..5 点阵：已达分的点用 accent，其余 hair —— 不给维度新配色。
          Row(
            children: <Widget>[
              for (var i = 1; i <= 5; i++)
                Container(
                  margin: const EdgeInsets.only(right: 4),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (value ?? 0) >= i ? tokens.accent : tokens.hair,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            def.description,
            style: TextStyle(
              fontFamily: AppFonts.body,
              fontFamilyFallback: AppFonts.bodyFallback,
              fontSize: 11,
              height: 1.4,
              color: tokens.meta,
            ),
          ),
        ],
      ),
    );
  }
}

/// 近 30 天均分曲线。
class _CurveSection extends StatelessWidget {
  const _CurveSection({
    required this.history,
    required this.t,
    required this.tokens,
  });

  final AsyncValue<List<MoodDayPoint>> history;
  final AppLocalizations t;
  final ThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _GroupHeader(text: t.moodPageRecent30, tokens: tokens),
        const SizedBox(height: 8),
        history.when(
          loading: () => const LinearProgressIndicator(),
          error: (Object error, StackTrace stack) => Text(
            '$error',
            style: _metaStyle(tokens),
          ),
          data: (List<MoodDayPoint> points) {
            final bool hasAny = points.any(
              (MoodDayPoint point) => point.average != null,
            );
            if (!hasAny) {
              return Text(
                t.moodPageCurveEmpty,
                key: const ValueKey<String>('mood-page-curve-empty'),
                style: _metaStyle(tokens),
              );
            }
            return SizedBox(
              height: 96,
              child: CustomPaint(
                key: const ValueKey<String>('mood-page-curve'),
                painter: _MoodCurvePainter(
                  points: points,
                  lineColor: tokens.slotHabit,
                  dotColor: tokens.accent,
                  gridColor: tokens.hairSoft,
                  axisColor: tokens.hair,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 均分折线：纵轴固定 1..5；`null` 处断开（不补零）。
class _MoodCurvePainter extends CustomPainter {
  const _MoodCurvePainter({
    required this.points,
    required this.lineColor,
    required this.dotColor,
    required this.gridColor,
    required this.axisColor,
  });

  final List<MoodDayPoint> points;
  final Color lineColor;
  final Color dotColor;
  final Color gridColor;
  final Color axisColor;

  static const double _min = 1;
  static const double _max = 5;

  @override
  void paint(Canvas canvas, Size size) {
    const double inset = 4;
    final double left = inset;
    final double right = size.width - inset;
    final double top = inset;
    final double bottom = size.height - inset;
    final double width = right - left;
    final double height = bottom - top;
    if (width <= 0 || height <= 0) {
      return;
    }

    final Paint grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var row = 0; row <= 4; row++) {
      final double y = top + height * row / 4;
      canvas.drawLine(Offset(left, y), Offset(right, y), grid);
    }
    canvas.drawLine(
      Offset(left, bottom),
      Offset(right, bottom),
      Paint()
        ..color = axisColor
        ..strokeWidth = 1,
    );

    final Paint line = Paint()
      ..color = lineColor
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Paint dot = Paint()..color = dotColor;

    Offset? previous;
    for (var i = 0; i < points.length; i++) {
      final double? value = points[i].average;
      if (value == null) {
        // 断开：不把「没记录」连成一条斜线。
        previous = null;
        continue;
      }
      final double x = points.length > 1
          ? left + width * i / (points.length - 1)
          : (left + right) / 2;
      final double ratio =
          (value.clamp(_min, _max).toDouble() - _min) / (_max - _min);
      final double y = top + height - ratio * height;
      final Offset current = Offset(x, y);
      if (previous != null) {
        canvas.drawLine(previous, current, line);
      }
      canvas.drawCircle(current, 2.2, dot);
      previous = current;
    }
  }

  @override
  bool shouldRepaint(_MoodCurvePainter oldDelegate) => true;
}

TextStyle _metaStyle(ThemeTokens tokens) => TextStyle(
  fontFamily: AppFonts.body,
  fontFamilyFallback: AppFonts.bodyFallback,
  fontSize: 12,
  height: 1.5,
  color: tokens.meta,
);