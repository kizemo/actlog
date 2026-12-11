import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_scope.dart';
import '../theme/app_tokens.dart';
import '../theme/density_profile.dart';

/// 完成度洗底的最大不透明度。
///
/// 洗底只做「一眼看出这天做了几成」的提示，不铺大面积色块。上限取 0.35
/// 而不是更低，是因为 `inkWash` 与 `paper` 只差 7/11/17 个色阶：压到 0.12
/// 后每通道只差 1–2、肉眼完全看不出来，等于「改了数值、观感没变」。0.35
/// 在浅色档叠出 `#F3F0E9`（对 `paper` Δ≈2.5/4/6）、深色档叠出 `#201C18`
/// （Δ≈6/5/4）—— 能看出层次，又不会把格子涂成色块。
const double _kMaxWashOpacity = 0.35;

/// 月历网格（spec §8.1）。
///
/// 每格两层信息：完成度淡洗底 + 形状徽标；今天另叠一个 `ink` 实心标记。
/// 格子之间**不画网格线**，只靠留白与格高分隔（B80 W3）。
class CalendarMonthView extends StatelessWidget {
  /// 创建月历。
  const CalendarMonthView({
    super.key,
    required this.month,
    required this.days,
    this.today,
    this.onPickDay,
  });

  /// 月份 `YYYY-MM`。
  final String month;

  /// 逐日摘要。
  final List<CalendarDaySummary> days;

  /// 今天（用于实心标记）。
  final String? today;

  /// 点某天的回调。
  final void Function(String date)? onPickDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final AppLocalizations l10n = _l10nOf(context);
    final DensityProfile density = _densityOf(theme);
    final byDate = <String, CalendarDaySummary>{
      for (final day in days) day.date: day,
    };
    final grid = buildMonthGrid(month, today: today ?? '');
    final pick = onPickDay;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.calendarMonthLabel(month), style: theme.textTheme.titleLarge),
        const SizedBox(height: AppTokens.gapCard),
        Row(
          children: [
            for (final label in l10n.calendarWeekdaysShort)
              Expanded(
                child: Center(
                  child: Text(label, style: theme.textTheme.labelSmall),
                ),
              ),
          ],
        ),
        GridView.count(
          key: const ValueKey('month-grid'),
          crossAxisCount: 7,
          mainAxisExtent: density.calendarCellExtent,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final cell in grid)
              _DayCell(
                key: ValueKey('day-${cell.date}'),
                cell: cell,
                summary: byDate[cell.date],
                onTap: pick == null ? null : () => pick(cell.date),
              ),
          ],
        ),
      ],
    );
  }
}

/// 从主题反查密度档。
///
/// [DensityProfile] 只经 `AppTheme` 落成 `TextTheme` 字号，没有独立的读取
/// 入口（`app_theme.dart` 不在本单元写集内）。口径与 `widgets\section_card.dart`
/// 一致：按正文字号反查，查不到回退舒适档（测试里用的 Material 默认主题
/// 就是这样落进舒适档的）。
DensityProfile _densityOf(ThemeData theme) {
  final size = theme.textTheme.bodyLarge?.fontSize;
  for (final density in DensityProfile.values) {
    if (density.bodySize == size) {
      return density;
    }
  }
  return DensityProfile.comfortable;
}

/// 取当前语言的文案表。
///
/// 既有测试（`test\calendar_month_view_test.dart`）直接在本控件外面套一个
/// `MaterialApp`、**不套** `L10nScope` ⇒ 硬取会抛 FlutterError 打挂既有测试。
/// 口径与 `widgets\shell\app_top_bar.dart` 一致：取不到 scope 时回落中文态。
AppLocalizations _l10nOf(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<L10nScope>()?.localizations ??
    AppLocalizations.zh;

/// 日号（不补零）：`2026-11-07` → `7`。
String _dayNumber(String date) {
  final parsed = parseIsoDate(date);
  return parsed == null ? date : parsed.day.toString();
}

/// 单日格：今天与周末各走一条**互不抢**的通道。
///
/// - **今天**走「标记」：`ink` 实心方块 + `paper` 反白日号（颜色 × 形状双通道），
///   日号 w600，并在日号**下方**单独一行写「今 / Today」；
/// - **周末**走「弱化」：与工作日同底（不再铺 `sunken`），只把日号降成 `meta`
///   中性灰 —— 赭石只承载「缺口 / 警示」，周末不标红；
/// - 今天恰逢周末时两条同时成立：反白日号压在实心方块上，不会被灰字吞掉。
///
/// 判定直接复用 `packages/core_data` 的 `CalendarCell.isToday` / `isWeekend`，
/// 不在这里重算星期 —— 单一真源在 `buildMonthGrid`。
class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.cell,
    required this.summary,
    required this.onTap,
  });

  final CalendarCell cell;
  final CalendarDaySummary? summary;
  final VoidCallback? onTap;

  /// 今天：可用 `calendar-cell-today` 定位，方块本身是 `calendar-today-marker`。
  bool get _isToday => cell.isToday;

  /// 周末弱化只作用在本月格；补白格已用 `faint` 日号降权，不再叠底色。
  bool get _isWeekend => cell.isWeekend && cell.inMonth;

  /// 完成度洗底：只在「有数据且真的做了一点」时铺，封顶 [_kMaxWashOpacity]。
  ///
  /// 低完成度按比例加深，0% / 无数据一律不铺底 —— 空白格保持纸色，网格才
  /// 不会被一堆浅色块填满。
  Color? _fill(ThemeTokens t) {
    final day = summary;
    if (day == null || day.planTotal <= 0 || day.planDone <= 0) {
      return null;
    }
    final double raw = day.planDone / day.planTotal;
    final double ratio = raw <= 0 ? 0 : (raw >= 1 ? 1 : raw);
    return t.inkWash.withValues(alpha: ratio * _kMaxWashOpacity);
  }

  /// 日号颜色。
  ///
  /// 今天反白（压在实心块上）；补白格恒 `faint`；周末 `meta` 中性灰；其余 `ink`。
  Color _dayNumberColor(ThemeTokens t) {
    if (_isToday) {
      return t.paper;
    }
    if (!cell.inMonth) {
      return t.faint;
    }
    if (_isWeekend) {
      return t.meta;
    }
    return t.ink;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = context.tokens;
    final density = _densityOf(theme);
    final AppLocalizations l10n = _l10nOf(context);
    final day = summary;
    final String number = _dayNumber(cell.date);

    // 无边框、无外 margin：格子之间只靠留白分隔。日号与角标是 Column 的两行，
    // 竖直错开由**结构**保证，不靠 Positioned 微调，也不会互相重叠。
    Widget content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: density.calendarCellPadH,
        vertical: density.calendarCellPadV,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.radius),
        color: _fill(t),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (_isToday)
            _todayMarker(theme, t, density, number)
          else
            Text(
              number,
              style: theme.textTheme.labelLarge?.copyWith(
                fontSize: density.calendarDaySize,
                color: _dayNumberColor(t),
              ),
            ),
          if (_isToday)
            _todayLabelLine(theme, t, l10n, day?.badge)
          else if (day != null)
            Text(
              day.badge,
              style: theme.textTheme.labelSmall?.copyWith(color: t.meta),
            ),
        ],
      ),
    );

    // 两条通道各打一个稳定 key；今天恰逢周末时两个 key 同时存在（嵌套而非互斥）。
    if (_isWeekend) {
      content = KeyedSubtree(
        key: const ValueKey('calendar-cell-weekend'),
        child: content,
      );
    }
    if (_isToday) {
      content = KeyedSubtree(
        key: const ValueKey('calendar-cell-today'),
        child: content,
      );
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radius),
      child: content,
    );
  }

  /// 今天：`ink` 实心方块 + `paper` 反白日号。
  ///
  /// 颜色（反白）× 形状（方块）双通道，不依赖单一线条粗细；边长走
  /// [DensityProfile.todayMarkSize]，不在控件里写死像素。用 `width` / `height`
  /// 定死方块尺寸（而不是只给 `minWidth`）：`Container` 带 `alignment` 时会
  /// 撑满可用宽，方块就会变成一条横贯整格的色带。
  Widget _todayMarker(
    ThemeData theme,
    ThemeTokens t,
    DensityProfile density,
    String number,
  ) {
    return Container(
      key: const ValueKey('calendar-today-marker'),
      width: density.todayMarkSize,
      height: density.todayMarkSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.ink,
        borderRadius: BorderRadius.circular(AppTokens.radius),
      ),
      child: Text(
        number,
        style: theme.textTheme.labelLarge?.copyWith(
          fontSize: density.calendarDaySize,
          color: t.paper,
          fontWeight: FontWeight.w600,
          height: 1,
        ),
      ),
    );
  }

  /// 「今 / Today」角标：日号**下方**单独一行（与形状徽标同行）。
  ///
  /// 中英统一走这一行 —— 中文单字与英文单词因此不会一个贴角、一个换行，
  /// 排版只有一种行为。
  ///
  /// - `softWrap: false` + `overflow: ellipsis`：单词比格宽还长时**不折行** ——
  ///   折行会把这一行撑成两行，格高随即不够，第三行直接 RenderFlex 溢出；
  ///   单行 + 省略号则最多一行、绝不溢出；
  /// - `Flexible` + `TextAlign.center`：单词在剩余宽度里居中，且永远不越出格子。
  Widget _todayLabelLine(
    ThemeData theme,
    ThemeTokens t,
    AppLocalizations l10n,
    String? shapeBadge,
  ) {
    return Row(
      children: [
        if (shapeBadge != null)
          Text(
            shapeBadge,
            style: theme.textTheme.labelSmall?.copyWith(color: t.meta),
          ),
        Flexible(
          child: Text(
            l10n.calendarTodayBadge,
            textAlign: TextAlign.center,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: t.meta,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}