// apps/desktop/test/b62_save_latency_bench_test.dart
//
// B62 W1：移动端「新增模式保存耗时」可复现基准装置。
//
// 测量对象（与 B61 弹层保存链对齐）：
//   `mobile_entry_detail_sheet.dart` 新增模式 `_save()` 的仓储段
//     await repo.create(date:, title:, detail:)
//     await repo.listByDate(date) + 确认新行在库
//   = `PlanItemRepository.create`（repositories.dart:355）→ `_insert`
//     （oplog 事务 + plan_item 插入）→ 按日期回读。
//
// 测量边界：
//   * 起点：调用 `create` 前一刻（对应弹层 `await repo.create(...)` 之前）；
//   * 终点：`listByDate` 返回且新 id 命中（对应弹层 `rows.any((row) => row.id == id)`）；
//   * 不含：点击事件派发、setState / provider invalidate / Navigator.pop /
//     SnackBar、任何 pump / pumpAndSettle、widget 框架开销；
//   * 含：uuidV7 生成、oplog 事务写、SQLite insert、回读查询。
//
// 为什么用普通 `test()` 而不是 `testWidgets`：
//   `testWidgets` 默认 FakeAsync，`Stopwatch` 量不到真实异步耗时（本任务最大坑）。
//   普通 `test()` 的 body 跑在真实事件循环里，`Stopwatch` 直接反映墙钟时间；
//   夹具沿用 b61 先例（内存 drift 库 + 真仓储），不碰生产代码、不需要 seam。
//
// 装置健壮性（R5）：坏样本用例在同一 `_runRounds` 装置上，把保存链替换为
//   「先等 50 ms 再走同一 create + 回读」，p95 必须显著高于好样本；
//   注入只在测试侧，生产代码零改动。
//
// 口径：只做同机相对基准；不设机器相关硬阈值（flake 源），
//   sanity 上限 5000 ms 仅防挂死。
import 'dart:convert';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定日期：仓储只做格式校验，与真实「今天」无关。
const String _today = '2026-12-05';

/// 每类样本的轮数（派工书要求 N >= 20）。
const int _rounds = 25;

/// 坏样本注入的延迟量级（毫秒）。
const int _badDelayMs = 50;

/// 单轮 sanity 上限（毫秒）：只防挂死，不是性能判据。
const double _sanityCapMs = 5000;

/// 鉴别力阈值（毫秒）：注入 50 ms，留 20 ms 噪声余量。
const double _minDiscriminationMs = 30;

/// 一轮测量结果。
class _Sample {
  _Sample(this.kind, this.samplesMs);

  final String kind;
  final List<double> samplesMs;

  double get medianMs => _quantile(0.50);
  double get p95Ms => _quantile(0.95);
  double get maxMs => samplesMs.reduce(math.max);

  /// 最近秩分位数（nearest-rank）：N=25 时 median = 第 13 小，p95 = 第 24 小。
  double _quantile(double q) {
    final List<double> sorted = List<double>.of(samplesMs)..sort();
    final int rank = (q * sorted.length).ceil().clamp(1, sorted.length);
    return sorted[rank - 1];
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'kind': kind,
        'n': samplesMs.length,
        'median_ms': _round3(medianMs),
        'p95_ms': _round3(p95Ms),
        'max_ms': _round3(maxMs),
        'samples_ms': <double>[
          for (final double value in samplesMs) _round3(value),
        ],
      };
}

double _round3(double value) => (value * 1000).round() / 1000;

/// 机器可读输出：runner 按 `B62BENCH ` 前缀逐行解析。
void _report(_Sample sample) {
  debugPrint('B62BENCH ${jsonEncode(sample.toJson())}');
}

/// 本装置的测量主体：每轮独立夹具（新内存库 + 真仓储）。
///
/// 夹具预热（不计时）：首次查询触发 drift 懒开库 + 建表迁移，
/// 这段是一次性启动成本，不属于「保存」耗时，故放在 Stopwatch 之外。
Future<List<double>> _runRounds({
  required int rounds,
  required Future<void> Function(PlanItemRepository repo, int round) save,
}) async {
  final List<double> samples = <double>[];
  for (int i = 0; i < rounds; i++) {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b62-save-latency-bench',
    );
    try {
      await repos.planItem.listByDate(_today);
      final Stopwatch stopwatch = Stopwatch()..start();
      await save(repos.planItem, i);
      stopwatch.stop();
      final double ms = stopwatch.elapsedMicroseconds / 1000.0;
      expect(
        ms,
        lessThan(_sanityCapMs),
        reason: 'round $i exceeded the sanity cap (possible hang, not a perf verdict)',
      );
      samples.add(ms);
    } finally {
      await db.close();
    }
  }
  return samples;
}

/// 全局预热：isolate 内第一次 create 会额外付 JIT / sqlite 动态库装载成本。
/// 预热轮弃用，不计入统计（否则 max 会被一次性冷启动抬高）。
Future<void> _warmUp(
  Future<void> Function(PlanItemRepository repo, int round) save,
) async {
  await _runRounds(rounds: 1, save: save);
}

/// 好样本：与弹层 `_save()` 新增分支同一序列（create + 回读确认）。
Future<void> _saveNewEntry(
  PlanItemRepository repo,
  int round,
  String prefix,
) async {
  final String id = await repo.create(
    date: _today,
    title: '$prefix-$round',
    detail: 'b62-save-latency-bench',
  );
  final List<PlanItemData> rows = await repo.listByDate(_today);
  if (!rows.any((PlanItemData row) => row.id == id)) {
    throw StateError('created id=$id not found after read-back');
  }
}

/// 坏样本：同一保存序列之前注入 [delayMs]，模拟慢仓储/慢链路回归。
Future<void> _saveNewEntrySlow(
  PlanItemRepository repo,
  int round,
  String prefix,
  Duration delay,
) async {
  await Future<void>.delayed(delay);
  await _saveNewEntry(repo, round, prefix);
}

void main() {
  test('B62 good: new-entry save create + read-back, $_rounds rounds', () async {
    Future<void> save(PlanItemRepository repo, int round) =>
        _saveNewEntry(repo, round, 'good');
    await _warmUp(save);
    final _Sample good = _Sample(
      'good',
      await _runRounds(rounds: _rounds, save: save),
    );
    _report(good);
    expect(good.samplesMs.length, _rounds);
  });

  test('B62 red: +${_badDelayMs}ms injected on the same apparatus', () async {
    Future<void> goodSave(PlanItemRepository repo, int round) =>
        _saveNewEntry(repo, round, 'goodref');
    Future<void> badSave(PlanItemRepository repo, int round) =>
        _saveNewEntrySlow(
          repo,
          round,
          'bad',
          const Duration(milliseconds: _badDelayMs),
        );
    await _warmUp(goodSave);
    await _warmUp(badSave);
    final _Sample goodRef = _Sample(
      'good_ref',
      await _runRounds(rounds: _rounds, save: goodSave),
    );
    final _Sample bad = _Sample(
      'bad',
      await _runRounds(rounds: _rounds, save: badSave),
    );
    _report(goodRef);
    _report(bad);
    final double p95Delta = bad.p95Ms - goodRef.p95Ms;
    final double medianDelta = bad.medianMs - goodRef.medianMs;
    debugPrint(
      'B62BENCH-DELTA ${jsonEncode(<String, Object?>{
        'p95_delta_ms': _round3(p95Delta),
        'median_delta_ms': _round3(medianDelta),
        'min_discrimination_ms': _minDiscriminationMs,
      })}',
    );
    // R5：装置必须看得见坏样本。注入 50 ms 时 p95/median 都至少抬高 30 ms；
    // 若这里红，说明计时/统计/夹具结构坏了，而不是性能好坏。
    expect(
      p95Delta,
      greaterThanOrEqualTo(_minDiscriminationMs),
      reason: 'bad p95 must exceed good p95 by >= $_minDiscriminationMs ms',
    );
    expect(
      medianDelta,
      greaterThanOrEqualTo(_minDiscriminationMs),
      reason: 'bad median must exceed good median by >= $_minDiscriminationMs ms',
    );
  });
}