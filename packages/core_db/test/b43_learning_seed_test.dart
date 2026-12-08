// ignore_for_file: public_member_api_docs
// =============================================================================
// core_db · 学习种子第二批（B43 · Worker A）
// =============================================================================
// `seedLearningModule` 在既有「3 分类 / 1 资料 / 100 片」之外，再补一套
// 「行动日志」栏目 + fluxlog 必读讲义 + 5 分节 + 1 条学习计划。
//
// 钉住的口径：
//   * 分类「行动日志」sort_order = 3、未归档；
//   * 资料标题逐字与讲义 H1 一致，`source` 是 `asset:` 资源路径（不是本机绝对
//     路径、也不是下载地址），`source_url` 为 NULL（随包分发不联网）；
//   * 5 个分节标题**逐字**（第三条里是 ASCII 直引号 `U+0022`），各 15 分钟、
//     sort_order 1..5（B45 起由 12 提到 15，与扩写后的正文匹配）；
//   * 计划 weekday_mask = 21（周一/周三/周五）、daily_minutes = 15、
//     start_day = 2026-01-05、status = 'active'；
//   * 幂等：重复调用不新增行、不覆盖用户改过的字段。
//
// 判别性：撤掉任何一种 seed 语句（分类 / 资料 / 分节 / 计划）都会让本文件至少
// 一条变红；把标题里的直引号换成中文引号也会红。
// =============================================================================

import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:test/test.dart';

void main() {
  late FluxLogDatabase db;

  setUp(() async {
    db = openInMemoryFluxLogDatabase();
    // 第一次查询才真正建表（drift 懒建），必须先戳一下再 seed。
    await db.customSelect('SELECT 1').get();
    await seedLearningModule(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<QueryRow> one(String sql, [List<Variable<Object>>? vars]) {
    return db
        .customSelect(sql, variables: vars ?? <Variable<Object>>[])
        .getSingle();
  }

  Future<int> count(String table) async {
    final QueryRow row = await one('SELECT COUNT(*) AS c FROM $table');
    return row.read<int>('c');
  }

  group('分类「行动日志」', () {
    test('固定 id / 名称 / sort_order = 3 / 未归档', () async {
      final QueryRow row = await one(
        'SELECT name, sort_order, archived FROM learning_category WHERE id = ?',
        <Variable<Object>>[const Variable<String>(learningSeedCategoryFluxLogId)],
      );
      expect(row.read<String>('name'), '行动日志');
      expect(row.read<int>('sort_order'), 3);
      expect(row.read<int>('archived'), 0);
    });
  });

  group('资料「用日志帮助精进 —— FluxLog必读」', () {
    test('标题逐字、挂在行动日志下、source 是 asset: 路径、不联网', () async {
      final QueryRow row = await one(
        'SELECT category_id, title, source, total_minutes, archived, '
        'sort_order, source_url FROM learning_material WHERE id = ?',
        <Variable<Object>>[
          const Variable<String>(learningSeedMaterialFluxLogGuideId),
        ],
      );
      expect(row.read<String>('category_id'), learningSeedCategoryFluxLogId);
      expect(row.read<String>('title'), '用日志帮助精进 —— FluxLog必读');
      expect(
        row.read<String>('source'),
        'asset:assets/learning/actlog_guide.md',
      );
      expect(row.read<int>('total_minutes'), 75);
      expect(row.read<int>('archived'), 0);
      expect(row.read<int>('sort_order'), 1);
      expect(row.read<String?>('source_url'), isNull);
    });
  });

  group('5 个分节', () {
    test('id / 标题逐字 / 每节 15 分钟 / sort_order 1..5', () async {
      final List<QueryRow> rows = await db
          .customSelect(
            'SELECT id, title, minutes, sort_order FROM learning_section '
            'WHERE material_id = ? ORDER BY sort_order',
            variables: <Variable<Object>>[
              const Variable<String>(learningSeedMaterialFluxLogGuideId),
            ],
          )
          .get();

      expect(rows.length, 5);
      for (var i = 0; i < rows.length; i++) {
        expect(
          rows[i].read<String>('id'),
          '$learningSeedFluxLogSectionIdPrefix${i + 1}',
        );
        expect(rows[i].read<String>('title'), learningSeedFluxLogGuideSections[i]);
        expect(rows[i].read<int>('minutes'), 15);
        expect(rows[i].read<int>('sort_order'), i + 1);
      }
      // 第三条必须是 ASCII 直引号（换成中文引号正文就取不到）。
      expect(rows[2].read<String>('title'), contains('"要做"'));
      // 全部分节标题禁止中文弯引号，否则与正文 `## ` 行逐字匹配会错位。
      for (final QueryRow row in rows) {
        expect(row.read<String>('title'), isNot(contains('\u201C')));
        expect(row.read<String>('title'), isNot(contains('\u201D')));
      }
    });
  });

  group('学习计划', () {
    test('每周一/三/五、每天 15 分钟、起始日 2026-01-05、生效中', () async {
      final QueryRow row = await one(
        'SELECT material_id, weekday_mask, daily_minutes, start_day, status '
        'FROM learning_plan WHERE id = ?',
        <Variable<Object>>[const Variable<String>(learningSeedFluxLogPlanId)],
      );
      expect(row.read<String>('material_id'), learningSeedMaterialFluxLogGuideId);
      expect(row.read<int>('weekday_mask'), 21);
      expect(row.read<int>('daily_minutes'), 15);
      expect(row.read<String>('start_day'), '2026-01-05');
      expect(row.read<String>('status'), 'active');
    });
  });

  group('幂等', () {
    test('再 seed 一次：四张表行数不变（4 / 2 / 105 / 1）', () async {
      expect(await count('learning_category'), 4);
      expect(await count('learning_material'), 2);
      expect(await count('learning_section'), 105);
      expect(await count('learning_plan'), 1);

      await seedLearningModule(db);

      expect(await count('learning_category'), 4);
      expect(await count('learning_material'), 2);
      expect(await count('learning_section'), 105);
      expect(await count('learning_plan'), 1);
    });

    test('用户改过的分节标题不会被 seed 覆盖', () async {
      const String sectionId = '${learningSeedFluxLogSectionIdPrefix}1';
      await db.customStatement(
        'UPDATE learning_section SET title = ? WHERE id = ?',
        <Object?>['用户改过的标题', sectionId],
      );

      await seedLearningModule(db);

      final QueryRow row = await one(
        'SELECT title FROM learning_section WHERE id = ?',
        <Variable<Object>>[const Variable<String>(sectionId)],
      );
      expect(row.read<String>('title'), '用户改过的标题');
    });
  });
}