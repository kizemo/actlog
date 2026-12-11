/// 密度三档（TOKENS.md §2.1）。
///
/// 机制：只换这一组变量，正文列宽 / 时间轴宽度 / 栏宽**不动**。
/// 禁止在 widget 里逐处写死像素 —— 一律读本枚举。
enum DensityProfile {
  /// 紧凑档。
  compact(
    bodySize: 14,
    lineHeight: 1.5,
    labelSize: 12,
    h2Size: 17,
    padH: 11,
    padV: 9,
    gapSec: 16,
    calendarCellExtent: 48,
    calendarCellPadH: 2,
    calendarCellPadV: 3,
    calendarDaySize: 14,
    todayMarkSize: 20,
    controlMinSize: 28,
  ),

  /// 舒适档（默认）。
  comfortable(
    bodySize: 15,
    lineHeight: 1.66,
    labelSize: 12.5,
    h2Size: 19,
    padH: 14,
    padV: 12,
    gapSec: 22,
    calendarCellExtent: 56,
    calendarCellPadH: 3,
    calendarCellPadV: 3,
    calendarDaySize: 15,
    todayMarkSize: 22,
    controlMinSize: 32,
  ),

  /// 宽松档。
  roomy(
    bodySize: 16.5,
    lineHeight: 1.84,
    labelSize: 13.5,
    h2Size: 21,
    padH: 18,
    padV: 16,
    gapSec: 28,
    calendarCellExtent: 64,
    calendarCellPadH: 4,
    calendarCellPadV: 4,
    calendarDaySize: 16,
    todayMarkSize: 24,
    controlMinSize: 36,
  );

  /// 构造密度档位；各字段含义见下方同名成员。
  const DensityProfile({
    required this.bodySize,
    required this.lineHeight,
    required this.labelSize,
    required this.h2Size,
    required this.padH,
    required this.padV,
    required this.gapSec,
    required this.calendarCellExtent,
    required this.calendarCellPadH,
    required this.calendarCellPadV,
    required this.calendarDaySize,
    required this.todayMarkSize,
    required this.controlMinSize,
  });

  /// 正文字号。
  final double bodySize;

  /// 正文行高。
  final double lineHeight;

  /// 标签字号。
  final double labelSize;

  /// 段标题字号。
  final double h2Size;

  /// 卡片内边距横向。
  final double padH;

  /// 卡片内边距纵向。
  final double padV;

  /// 段间距。
  final double gapSec;

  /// 月历单格高度（`TOKENS.md §2.1` 之外的日历专用档位）。
  ///
  /// 月历曾把 `52` 写死在 `GridView.count(mainAxisExtent:)` 里，密度三档
  /// 对它完全失效；换成这一档后三种密度各自给出「一行日号 + 一行角标」的
  /// 足够行高（48 / 56 / 64），窄视口不再靠压缩行高换空间。
  final double calendarCellExtent;

  /// 月历单格横向内边距。
  ///
  /// 只做呼吸，不做网格线：格子之间靠留白分隔（无边框），内边距因此
  /// 比一般卡片更小。
  final double calendarCellPadH;

  /// 月历单格纵向内边距。
  final double calendarCellPadV;

  /// 月历日号字号。
  ///
  /// 日号是格子里的主体信息，`labelLarge`（= [labelSize]，12–13.5px）在
  /// 48–64px 的格里明显偏小；这一档让日号落到正文级（14–16px），
  /// 与 `DESIGN.md`「正文 ≥14px」一致。
  final double calendarDaySize;

  /// 今天标记的实心方块边长。
  ///
  /// 今天 = `ink` 实心方块 + `paper` 反白日号（颜色 × 形状双通道）。方块
  /// 尺寸必须随密度档一起变，否则宽松档里方块会显得比日号还小。
  final double todayMarkSize;

  /// 控件最小可点尺寸（翻月 / 今天按钮）。
  ///
  /// 取代控件内写死的 `28`：紧凑档 28 保住窄屏，宽松档 36 让点击目标
  /// 与放大后的日号同比例。
  final double controlMinSize;
}
