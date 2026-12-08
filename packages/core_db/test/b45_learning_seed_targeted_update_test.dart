// ignore_for_file: public_member_api_docs
// =============================================================================
// core_db · B45 · D-45-c / D-45-d：存量库受控定向补写
// =============================================================================
// 用户看到的现象：学习页某份必读资料的分节正文是**空白**。根因是 B43 已经把
// 「旧标题 + 12 分钟」的种子行写进老库，而 B44/B45 换掉了正文结构 ⇒ 标题逐字
// 匹配对不上 ⇒ 取不到正文。`INSERT OR IGNORE` 对已存在的行不生效，所以必须
// 做一次**定向 UPDATE**，且必须满足两个条件才允许动一行：
//   ① 固定 seed id；② 当前值逐字等于已知的旧种子值。
// 用户改过任何一个字 / 一个数字 ⇒ 条件不命中 ⇒ 该行原样不动。
//
// 判别性（好样本 / 坏样本成对出现）：
//   * 好样本：把库回退成 B43 那版再 seed ⇒ 标题换新、时长 12→15、60→75、12→15，
//     且 5 个新标题都能在正文里逐字命中 `## ` 行（= 正文档真的取得到）；
//   * 坏样本：先把某些字段改成「用户自己的值」再 seed ⇒ 那些值必须原样不动，
//     而没被改过的行照旧被补写；
//   * 撤掉 UPDATE 块 ⇒ 好样本全红；把守卫退化成「只按 id 更新」⇒ 坏样本红。
// =============================================================================

import 'dart:io';

import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:test/test.dart';

/// 源文章（相对 `packages/core_db`；`dart test` 的工作目录即包根）。
const String _guideRelPath = '../../docs/learning/actlog_guide.md';

void main() {
  late FluxLogDatabase db;
  late String guideText;

  setUpAll(() {
    guideText = File(_guideRelPath).readAsStringSync();
  });

  setUp(() async {
    db = openInMemoryFluxLogDatabase();
    // drift 懒建表：先戳一次，seed 才有表可写。
    await db.customSelect('SELECT 1').get();
  });

  tearDown(() async {
    await db.close();
  });

  Future<List<QueryRow>> sections(FluxLogDatabase db) {
    return db
        .customSelect(
          'SELECT id, title, minutes, sort_order FROM learning_section '
          'WHERE material_id = ? ORDER BY sort_order',
          variables: <Variable<Object>>[
            const Variable<String>(learningSeedMaterialFluxLogGuideId),
          ],
        )
        .get();
  }

  Future<int> intOf(String sql, List<Variable<Object>> vars) async {
    final QueryRow row = await db
        .customSelect(sql, variables: vars)
        .getSingle();
    return row.read<int>('v');
  }

  Future<int> materialTotal() => intOf(
    'SELECT total_minutes AS v FROM learning_material WHERE id = ?',
    <Variable<Object>>[
      const Variable<String>(learningSeedMaterialFluxLogGuideId),
    ],
  );

  Future<int> planDaily() => intOf(
    'SELECT daily_minutes AS v FROM learning_plan WHERE id = ?',
    <Variable<Object>>[const Variable<String>(learningSeedFluxLogPlanId)],
  );

  Future<String> materialTitle() async {
    final QueryRow row = await db
        .customSelect(
          'SELECT title AS v FROM learning_material WHERE id = ?',
          variables: <Variable<Object>>[
            const Variable<String>(learningSeedMaterialFluxLogGuideId),
          ],
        )
        .getSingle();
    return row.read<String>('v');
  }

  /// 把 fluxlog 那套种子**回退成 B43 那版**（标题 / 分节时长 / 汇总 / 计划日分钟），
  /// 用来在内存里复刻「用户机器上那个已经存在的旧库」。
  Future<void> downgradeToB43(FluxLogDatabase db) async {
    for (final MapEntry<String, String> entry
        in learningSeedFluxLogGuideLegacySectionTitles.entries) {
      await db.customStatement(
        'UPDATE learning_section SET title = ? WHERE id = ?',
        <Object?>[entry.value, entry.key],
      );
    }
    for (var no = 1; no <= learningSeedFluxLogGuideSections.length; no++) {
      await db.customStatement(
        'UPDATE learning_section SET minutes = ? WHERE id = ?',
        <Object?>[
          learningSeedFluxLogGuideLegacySectionMinutes,
          '$learningSeedFluxLogSectionIdPrefix$no',
        ],
      );
    }
    await db.customStatement(
      'UPDATE learning_material SET total_minutes = ? WHERE id = ?',
      <Object?>[
        learningSeedFluxLogGuideLegacySectionMinutes *
            learningSeedFluxLogGuideSections.length,
        learningSeedMaterialFluxLogGuideId,
      ],
    );
    await db.customStatement(
      'UPDATE learning_plan SET daily_minutes = ? WHERE id = ?',
      <Object?>[
        learningSeedFluxLogGuideLegacySectionMinutes,
        learningSeedFluxLogPlanId,
      ],
    );
    await db.customStatement(
      'UPDATE learning_material SET title = ? WHERE id = ?',
      <Object?>[
        learningSeedFluxLogGuideLegacyMaterialTitle,
        learningSeedMaterialFluxLogGuideId,
      ],
    );
  }

  group('新库：一次 seed 就是新口径', () {
    test('5 节 15 分钟 / 资料 75 / 计划每日 15，且标题与正文逐字对得上', () async {
      await seedLearningModule(db);

      final List<QueryRow> rows = await sections(db);
      expect(rows, hasLength(5));
      for (var i = 0; i < rows.length; i++) {
        expect(rows[i].read<String>('title'), learningSeedFluxLogGuideSections[i]);
        expect(rows[i].read<int>('minutes'), 15);
        expect(rows[i].read<int>('sort_order'), i + 1);
      }
      expect(await materialTotal(), 75);
      expect(await planDaily(), 15);
      expect(learningSeedFluxLogGuideTotalMinutes, 75);
      for (final String title in learningSeedFluxLogGuideSections) {
        expect(guideText, contains('## $title'));
      }
    });
  });

  group('存量 B43 库：定向 UPDATE 补写', () {
    test('5 节标题换成新版，5 节正文全部重新取得到', () async {
      await seedLearningModule(db);
      await downgradeToB43(db);

      // 前提校验：此刻确实是 B43 那版的旧标题（否则后面没有判别力）。
      final List<QueryRow> before = await sections(db);
      expect(
        before[1].read<String>('title'),
        '二、日志页：把今天摊开来看',
        reason: '回退夹具失效：库里不是 B43 旧标题',
      );
      expect(before[1].read<int>('minutes'), 12);

      await seedLearningModule(db);

      final List<QueryRow> after = await sections(db);
      expect(after, hasLength(5));
      for (var i = 0; i < after.length; i++) {
        final String title = after[i].read<String>('title');
        expect(title, learningSeedFluxLogGuideSections[i]);
        expect(
          guideText,
          contains('## $title'),
          reason: '分节「$title」在正文里取不到 ⇒ 学习页仍会空白',
        );
        expect(after[i].read<int>('minutes'), 15);
      }
    });

    test('资料总时长 60 → 75、计划每日 12 → 15', () async {
      await seedLearningModule(db);
      await downgradeToB43(db);
      expect(await materialTotal(), 60);
      expect(await planDaily(), 12);

      await seedLearningModule(db);

      expect(await materialTotal(), 75);
      expect(await planDaily(), 15);
    });

    test('资料标题：旧 actlog 标题 → 新 FluxLog 标题', () async {
      await seedLearningModule(db);
      await downgradeToB43(db);
      expect(
        await materialTitle(),
        learningSeedFluxLogGuideLegacyMaterialTitle,
        reason: '回退夹具失效：库里不是旧标题',
      );

      await seedLearningModule(db);

      expect(await materialTitle(), learningSeedMaterialFluxLogGuideTitle);
      expect(await materialTitle(), '用日志帮助精进 —— FluxLog必读');
    });

    test('幂等：连跑三次口径不变，行数不变', () async {
      await seedLearningModule(db);
      await downgradeToB43(db);
      await seedLearningModule(db);
      final List<QueryRow> once = await sections(db);
      await seedLearningModule(db);
      await seedLearningModule(db);
      final List<QueryRow> thrice = await sections(db);

      expect(
        thrice.map((QueryRow r) => r.read<String>('title')).toList(),
        once.map((QueryRow r) => r.read<String>('title')).toList(),
      );
      expect(await materialTotal(), 75);
      expect(await planDaily(), 15);
    });
  });

  group('用户编辑过的值：原样不动（坏样本）', () {
    test('改过标题 / 时长 / 汇总 / 计划的行不被覆盖，没改过的照旧补写', () async {
      await seedLearningModule(db);
      await downgradeToB43(db);

      const String sec2 = '${learningSeedFluxLogSectionIdPrefix}2';
      const String sec3 = '${learningSeedFluxLogSectionIdPrefix}3';
      await db.customStatement(
        'UPDATE learning_section SET title = ? WHERE id = ?',
        <Object?>['我的第二节', sec2],
      );
      await db.customStatement(
        'UPDATE learning_section SET minutes = ? WHERE id = ?',
        <Object?>[20, sec3],
      );
      await db.customStatement(
        'UPDATE learning_material SET total_minutes = 90 WHERE id = ?',
        <Object?>[learningSeedMaterialFluxLogGuideId],
      );
      await db.customStatement(
        'UPDATE learning_plan SET daily_minutes = 9 WHERE id = ?',
        <Object?>[learningSeedFluxLogPlanId],
      );
      await db.customStatement(
        'UPDATE learning_material SET title = ? WHERE id = ?',
        <Object?>['我的资料标题', learningSeedMaterialFluxLogGuideId],
      );

      await seedLearningModule(db);

      final List<QueryRow> rows = await sections(db);
      expect(
        rows[1].read<String>('title'),
        '我的第二节',
        reason: '用户改过的标题被 seed 覆盖了',
      );
      expect(
        rows[2].read<int>('minutes'),
        20,
        reason: '用户改过的时长被 seed 覆盖了',
      );
      // 没被用户改过的行仍然按旧值守卫补写。
      expect(rows[2].read<String>('title'), learningSeedFluxLogGuideSections[2]);
      expect(rows[3].read<String>('title'), learningSeedFluxLogGuideSections[3]);
      expect(rows[4].read<String>('title'), learningSeedFluxLogGuideSections[4]);
      expect(rows[0].read<int>('minutes'), 15);
      expect(await materialTotal(), 90, reason: '用户改过的资料总时长被覆盖了');
      expect(await planDaily(), 9, reason: '用户改过的计划日投入被覆盖了');
      expect(
        await materialTitle(),
        '我的资料标题',
        reason: '用户改过的资料标题被覆盖了',
      );
    });
  });

  group('learning_session 历史：一个字都不碰', () {
    test('已发生的日程行（时长快照 12 / done）在 seed 后原样保留', () async {
      await seedLearningModule(db);
      await db.customStatement(
        'INSERT INTO learning_session '
        '(id, plan_id, day, section_id, minutes, sort_order, status, '
        'completed_at, created_at, updated_at) '
        "VALUES ('sess-legacy-b45', ?, '2026-12-03', ?, 12, 1, 'done', "
        '1796274665007, 1764288000000, 1764288000000)',
        <Object?>[
          learningSeedFluxLogPlanId,
          '${learningSeedFluxLogSectionIdPrefix}1',
        ],
      );
      await downgradeToB43(db);

      await seedLearningModule(db);

      final QueryRow row = await db
          .customSelect(
            'SELECT minutes, status, completed_at FROM learning_session '
            'WHERE id = ?',
            variables: <Variable<Object>>[
              const Variable<String>('sess-legacy-b45'),
            ],
          )
          .getSingle();
      expect(row.read<int>('minutes'), 12, reason: '历史时长快照是事实，不得改');
      expect(row.read<String>('status'), 'done');
      expect(row.read<int>('completed_at'), 1796274665007);
      expect(
        await intOf('SELECT COUNT(*) AS v FROM learning_session', <Variable<Object>>[]),
        1,
        reason: '定向 UPDATE 不得增删历史行',
      );
    });
  });
}