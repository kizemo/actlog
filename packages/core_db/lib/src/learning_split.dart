// =============================================================================
// core_db · 学习分节「按 N 分钟分片」的**唯一真源**（schema v7）
// =============================================================================
// B35 的 D-35-a 裁决：「一节」= **15 分钟的时间片**，不是「文档里的一章」。
// 这条规则因此有两个调用方：
//   1. `learning_seed.dart`（onCreate 路径）—— 新建库直接按片插入；
//   2. `migrations.dart`（`from < 7` 升级路径）—— 存量库按片重排。
// 两边共用同一个函数 ⇒ **新库与升级库的结果逐字一致**
// （片 id / 片标题 / 片时长 / 资料内顺序全等）。
//
// 纪律：
//   · **纯函数**：无 IO、无全局状态、可单测；
//   · **幂等**：分节 id 已含 `#` ⇒ 视为「已切过」，原样返回，不重复拆；
//   · **不制造非法片**：`minutes <= 0` 时原样返回（库里由
//     `learning_section_minutes_check` 挡住，这里只是不写坏数据）。
// =============================================================================

/// 分片时长（分钟）的默认值：一「节」= 15 分钟。
const int learningSplitDefaultUnitMinutes = 15;

/// 分片 id 的分隔符：片 id = `<原 id>#<序号>`。
const String learningSplitIdSeparator = '#';

/// 一节被切成后的**一片**（= `learning_section` 的一行）。
final class LearningSectionPiece {
  /// 创建一片。
  const LearningSectionPiece({
    required this.id,
    required this.title,
    required this.minutes,
  });

  /// 片 id（`<原 id>#<序号>`；序号从 1 起）。
  final String id;

  /// 片标题（多片时带 `（i/N）` 后缀；单片时与原标题逐字相同）。
  final String title;

  /// 片时长（分钟；末片可能是余数，例如 20 分钟切成 15 + 5）。
  final int minutes;

  /// 可读摘要（调试用；不参与任何判据）。
  @override
  String toString() => 'LearningSectionPiece($id, $title, $minutes)';
}

/// 按 [unit] 分钟把一节切成若干片（**唯一真源的纯函数**）。
///
/// 规则（onCreate 种子与 v7 迁移共用，逐字照抄自 docs/b35-plan.md §3.1）：
///   · 片数 `N = ceil(minutes / unit)`；
///   · 片 id = `<原 id>#<i>`（`i` 从 1 起）；
///   · 片标题 = 多片时 `<原 title>（i/N）`，单片时与原标题逐字相同；
///   · 片时长 = 前 `N-1` 片各 `unit`，末片 = `minutes - (N-1) * unit`（可能是余数）。
///
/// 幂等：[id] 已含 `#` ⇒ 视为「已切过」，原样返回一片（迁移重跑不重复拆）。
///
/// [minutes] <= 0 时原样返回（`learning_section_minutes_check` 已保证库里不会出现）。
///
/// [unit] <= 0 抛 [ArgumentError]：那会让片数算不出来。
List<LearningSectionPiece> splitLearningSection(
  String id,
  String title,
  int minutes, [
  int unit = learningSplitDefaultUnitMinutes,
]) {
  if (unit <= 0) {
    throw ArgumentError.value(unit, 'unit', '分片时长必须大于 0');
  }
  if (id.contains(learningSplitIdSeparator) || minutes <= 0) {
    return <LearningSectionPiece>[
      LearningSectionPiece(id: id, title: title, minutes: minutes),
    ];
  }
  final int count = (minutes + unit - 1) ~/ unit;
  final List<LearningSectionPiece> pieces = <LearningSectionPiece>[];
  for (var index = 1; index <= count; index++) {
    final int pieceMinutes = index == count ? minutes - (count - 1) * unit : unit;
    pieces.add(
      LearningSectionPiece(
        id: '$id$learningSplitIdSeparator$index',
        title: count > 1 ? '$title（$index/$count）' : title,
        minutes: pieceMinutes,
      ),
    );
  }
  return pieces;
}
