// =============================================================================
// core_db · schema v5 学习五表迁移门禁
// =============================================================================
// 文件名沿用派工书写集里的 `learning_v4_migration_test.dart`，但**内容口径是 v5**：
// 盘上 `currentSchemaVersion` 在本次改动前已经是 4（v4 槽位被
// `project_milestone.start_date` 占用了），学习五表只能落在 v5。
// 详见 reports/b32-w1-report.md 的口径偏差一节。
//
// 三条判据（b19-plan §3.4）：
//   1. 空库：五张表的列 / 约束 / 索引逐项符合 §3.2 的列清单；
//   2. v4 老库升到最新版：五张表与六个索引补出，既有 18 张表的行与内容一行不动；
//   3. 重复打开：不重复建表、不重复插种子（幂等）。
//
// 每条结构判据都配了**坏样本**（应当被拒的写入），
// 因为「0 命中」不能证明约束真的生效 —— 约束可能压根没建。
// =============================================================================

import 'dart:io';

import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:test/test.dart';

import 'support/schema_source.dart';

/// 五张学习表的列签名（名 / 类型 / 可空 / 默认值 / 主键），逐列照 §3.2。
const Map<String, List<String>> expectedLearningTableColumns =
    <String, List<String>>{
      'learning_category': <String>[
        'id|TEXT|notnull=1|default=null|pk=1',
        'name|TEXT|notnull=1|default=null|pk=0',
        'sort_order|INTEGER|notnull=1|default=0|pk=0',
        'archived|INTEGER|notnull=1|default=0|pk=0',
        'created_at|INTEGER|notnull=1|default=null|pk=0',
        'updated_at|INTEGER|notnull=1|default=null|pk=0',
      ],
      'learning_material': <String>[
        'id|TEXT|notnull=1|default=null|pk=1',
        'category_id|TEXT|notnull=1|default=null|pk=0',
        'title|TEXT|notnull=1|default=null|pk=0',
        'source|TEXT|notnull=0|default=null|pk=0',
        'summary|TEXT|notnull=0|default=null|pk=0',
        'total_minutes|INTEGER|notnull=1|default=0|pk=0',
        'archived|INTEGER|notnull=1|default=0|pk=0',
        'sort_order|INTEGER|notnull=1|default=0|pk=0',
        'created_at|INTEGER|notnull=1|default=null|pk=0',
        'updated_at|INTEGER|notnull=1|default=null|pk=0',
      ],
      'learning_section': <String>[
        'id|TEXT|notnull=1|default=null|pk=1',
        'material_id|TEXT|notnull=1|default=null|pk=0',
        'title|TEXT|notnull=1|default=null|pk=0',
        'minutes|INTEGER|notnull=1|default=null|pk=0',
        'sort_order|INTEGER|notnull=1|default=null|pk=0',
        'created_at|INTEGER|notnull=1|default=null|pk=0',
        'updated_at|INTEGER|notnull=1|default=null|pk=0',
      ],
      'learning_plan': <String>[
        'id|TEXT|notnull=1|default=null|pk=1',
        'material_id|TEXT|notnull=1|default=null|pk=0',
        'weekday_mask|INTEGER|notnull=1|default=null|pk=0',
        'daily_minutes|INTEGER|notnull=1|default=null|pk=0',
        'start_day|TEXT|notnull=1|default=null|pk=0',
        'status|TEXT|notnull=1|default=null|pk=0',
        'created_at|INTEGER|notnull=1|default=null|pk=0',
        'updated_at|INTEGER|notnull=1|default=null|pk=0',
      ],
      'learning_session': <String>[
        'id|TEXT|notnull=1|default=null|pk=1',
        'plan_id|TEXT|notnull=1|default=null|pk=0',
        'day|TEXT|notnull=1|default=null|pk=0',
        'section_id|TEXT|notnull=1|default=null|pk=0',
        'minutes|INTEGER|notnull=1|default=null|pk=0',
        'sort_order|INTEGER|notnull=1|default=null|pk=0',
        'status|TEXT|notnull=1|default=null|pk=0',
        'completed_at|INTEGER|notnull=0|default=null|pk=0',
        'created_at|INTEGER|notnull=1|default=null|pk=0',
        'updated_at|INTEGER|notnull=1|default=null|pk=0',
      ],
    };

/// 六个索引：索引名 → 列名列表（顺序有意义）。
const Map<String, List<String>> expectedLearningIndexes =
    <String, List<String>>{
      'idx_learning_category_sort': <String>['sort_order', 'name'],
      'idx_learning_material_category': <String>['category_id', 'sort_order'],
      'idx_learning_section_material': <String>['material_id', 'sort_order'],
      'idx_learning_plan_status': <String>['status', 'material_id'],
      'idx_learning_session_plan_day': <String>['plan_id', 'day'],
      'idx_learning_session_day_status': <String>['day', 'status'],
    };

void main() {
  group('空库 · 学习五表结构', () {
    late ActLogDatabase db;

    setUp(() async {
      db = openInMemoryActLogDatabase();
      // 触发 onCreate。
      await db.customSelect('SELECT 1').get();
    });

    tearDown(() async {
      await db.close();
    });

    test('版本常量 = 5（v4 槽位已被 project_milestone.start_date 占用）', () {
      expect(currentSchemaVersion, 5);
    });

    test('五张表都在，且列 / 类型 / 可空性 / 默认值 / 主键逐列符合 §3.2', () async {
      for (final entry in expectedLearningTableColumns.entries) {
        final actual = await _columnSignatures(db, entry.key);
        expect(actual, entry.value, reason: '表 ${entry.key} 的列定义漂移了');
      }
    });

    test('五张表都**没有**正文列 / 同步列（进度追踪器，不是阅读器）', () async {
      for (final table in expectedLearningTableColumns.keys) {
        final names = await _columnNames(db, table);
        expect(
          names,
          isNot(anyOf(contains('content'), contains('body'))),
          reason: '表 $table 不该有正文列',
        );
        expect(
          names,
          isNot(
            anyOf(
              contains('deleted_at'),
              contains('origin_device_id'),
              contains('rev'),
            ),
          ),
          reason: '表 $table 不该有同步列（本批学习表不进同步白名单）',
        );
      }
    });

    test('具名约束：UNIQUE 与 CHECK 都在', () async {
      final categorySql = await _tableSql(db, 'learning_category');
      expect(categorySql, contains('learning_category_name_unique'));

      final sectionSql = await _tableSql(db, 'learning_section');
      expect(sectionSql, contains('learning_section_minutes_check'));

      final planSql = await _tableSql(db, 'learning_plan');
      expect(planSql, contains('learning_plan_weekday_mask_check'));
      expect(planSql, contains('learning_plan_status_check'));

      final sessionSql = await _tableSql(db, 'learning_session');
      expect(sessionSql, contains('learning_session_status_check'));
      expect(sessionSql, contains('learning_session_slot_unique'));
    });

    test('六个索引都在，且列顺序正确', () async {
      for (final entry in expectedLearningIndexes.entries) {
        expect(
          await _indexColumns(db, entry.key),
          entry.value,
          reason: '索引 ${entry.key} 缺失或列顺序漂移',
        );
      }
    });

    test('四张表都**没有**外键（§3.2 的显式裁决）', () async {
      for (final table in expectedLearningTableColumns.keys) {
        final rows = await db.customSelect('PRAGMA foreign_key_list("$table")').get();
        expect(rows, isEmpty, reason: '表 $table 不该建硬外键');
      }
    });

    test('坏样本：CHECK 与 UNIQUE 真的会拒（约束不止是「没命中」）', () async {
      // minutes > 0
      await expectLater(
        db.customStatement(
          'INSERT INTO learning_section '
          '(id, material_id, title, minutes, sort_order, created_at, updated_at) '
          "VALUES ('s-bad', 'm', '零时长', 0, 1, 1, 1)",
        ),
        throwsA(anything),
      );

      // weekday_mask BETWEEN 1 AND 127
      for (final mask in <int>[0, 128]) {
        await expectLater(
          db.customStatement(
            'INSERT INTO learning_plan '
            '(id, material_id, weekday_mask, daily_minutes, start_day, status, '
            'created_at, updated_at) '
            "VALUES ('p-bad-$mask', 'm', $mask, 30, '2026-01-01', 'active', 1, 1)",
          ),
          throwsA(anything),
          reason: 'weekday_mask = $mask 应被拒绝',
        );
      }

      // status IN (...)
      await expectLater(
        db.customStatement(
          'INSERT INTO learning_plan '
          '(id, material_id, weekday_mask, daily_minutes, start_day, status, '
          'created_at, updated_at) '
          "VALUES ('p-bad-x', 'm', 1, 30, '2026-01-01', 'running', 1, 1)",
        ),
        throwsA(anything),
      );
      await expectLater(
        db.customStatement(
          'INSERT INTO learning_session '
          '(id, plan_id, day, section_id, minutes, sort_order, status, '
          'created_at, updated_at) '
          "VALUES ('ss-bad', 'p', '2026-01-01', 's', 30, 1, 'doing', 1, 1)",
        ),
        throwsA(anything),
      );

      // UNIQUE (plan_id, day, section_id)：幂等物化的硬保证
      await db.customStatement(
        'INSERT INTO learning_plan '
        '(id, material_id, weekday_mask, daily_minutes, start_day, status, '
        'created_at, updated_at) '
        "VALUES ('p-ok', 'm', 127, 30, '2026-01-01', 'active', 1, 1)",
      );
      await db.customStatement(
        'INSERT INTO learning_session '
        '(id, plan_id, day, section_id, minutes, sort_order, status, '
        'created_at, updated_at) '
        "VALUES ('ss-1', 'p-ok', '2026-01-01', 's-1', 30, 1, 'planned', 1, 1)",
      );
      await expectLater(
        db.customStatement(
          'INSERT INTO learning_session '
          '(id, plan_id, day, section_id, minutes, sort_order, status, '
          'created_at, updated_at) '
          "VALUES ('ss-2', 'p-ok', '2026-01-01', 's-1', 30, 2, 'planned', 1, 1)",
        ),
        throwsA(anything),
      );

      // 分类重名
      await db.customStatement(
        'INSERT INTO learning_category '
        '(id, name, sort_order, archived, created_at, updated_at) '
        "VALUES ('c-1', '语言', 0, 0, 1, 1)",
      );
      await expectLater(
        db.customStatement(
          'INSERT INTO learning_category '
          '(id, name, sort_order, archived, created_at, updated_at) '
          "VALUES ('c-2', '语言', 1, 0, 1, 1)",
        ),
        throwsA(anything),
      );
    });
  });

  group('v4 老库 → v5', () {
    test('五张学习表与六个索引补出，既有 18 张表的行与内容一行不动', () async {
      final dir = Directory.systemTemp.createTempSync('actlog_learning_v5');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}${Platform.pathSeparator}actlog.db');

      // 造一个**真正的 v4 库**：v1 的 14 张 + v2/v3 的四张 + start_date 列。
      await _buildV4Database(file);

      // 升级前：记下旧表的行数与关键内容。
      final raw = sqlite.sqlite3.open(file.path);
      final todoCountBefore = _count(raw, 'todo');
      final goalCountBefore = _count(raw, 'goal');
      final milestoneBefore = raw.select(
        'SELECT id, title, start_date, target_date, note FROM project_milestone',
      );
      expect(todoCountBefore, 1);
      expect(goalCountBefore, 1);
      expect(milestoneBefore, hasLength(1));
      final learningTablesBefore = raw
          .select(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name LIKE 'learning_%'",
          )
          .map((r) => r['name'])
          .toList();
      expect(learningTablesBefore, isEmpty, reason: 'v4 库里不该已经有学习表');
      raw.close();

      // 打开 ⇒ 走 onUpgrade 的 `from < 5 && to >= 5` 分支。
      final upgraded = openActLogDatabase(file);
      addTearDown(upgraded.close);

      // 1) 五张表与六个索引补出。
      for (final table in expectedLearningTableColumns.keys) {
        final info = await upgraded
            .customSelect('PRAGMA table_info("$table")')
            .get();
        expect(info, isNotEmpty, reason: '升级后缺表 $table');
      }
      for (final index in expectedLearningIndexes.keys) {
        final found = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' AND name = ?",
              variables: <Variable<Object>>[Variable<String>(index)],
            )
            .get();
        expect(found, hasLength(1), reason: '升级后缺索引 $index');
      }

      // 2) 旧 18 张表一行不动（行数 + 内容）。
      final tables = await upgraded
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      expect(tables, hasLength(23), reason: 'v5 = 18 张旧表 + 5 张学习表');

      expect(
        (await upgraded.select(upgraded.todo).get()).map((r) => r.title),
        <String>['v4 待办'],
      );
      final goalRows = await upgraded.select(upgraded.goal).get();
      expect(goalRows, hasLength(1));
      expect(goalRows.single.title, 'v4 目标');

      final milestones = await upgraded.select(upgraded.projectMilestone).get();
      expect(milestones, hasLength(1));
      final milestone = milestones.single;
      expect(milestone.id, 'ms-v4');
      expect(milestone.title, 'v4 里程碑');
      // v4 已有列的值必须原样保留（升级只加表，不该动任何既有行）。
      expect(milestone.startDate, '2026-11-01');
      expect(milestone.targetDate, '2026-11-15');
      expect(milestone.note, '原样保留的备注');

      // 3) 版本号落库。
      final userVersion = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(userVersion.data['user_version'], 5);

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data['integrity_check'], 'ok');
    });
  });

  group('重复打开与种子幂等', () {
    test('同一文件库打开三次：表数不变、种子不重复', () async {
      final dir = Directory.systemTemp.createTempSync('actlog_learning_seed');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}${Platform.pathSeparator}actlog.db');

      Future<(int, int, int, int)> openAndSeed() async {
        final db = openActLogDatabase(file);
        await seedLearningModule(db);
        final tables = await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name NOT LIKE 'sqlite_%'",
            )
            .get();
        final categories =
            await db.customSelect('SELECT COUNT(*) AS c FROM learning_category').getSingle();
        final materials =
            await db.customSelect('SELECT COUNT(*) AS c FROM learning_material').getSingle();
        final sections =
            await db.customSelect('SELECT COUNT(*) AS c FROM learning_section').getSingle();
        final result = (
          tables.length,
          categories.data['c']! as int,
          materials.data['c']! as int,
          sections.data['c']! as int,
        );
        await db.close();
        return result;
      }

      final first = await openAndSeed();
      final second = await openAndSeed();
      final third = await openAndSeed();

      expect(first, (23, 3, 1, 50), reason: '首次打开：23 表 + 3 分类 + 1 资料 + 50 分节');
      expect(second, first, reason: '第二次打开不应该任何东西翻倍');
      expect(third, first, reason: '第三次打开同理（幂等）');
    });
  });

  group('种子内容', () {
    late ActLogDatabase db;

    setUp(() async {
      db = openInMemoryActLogDatabase();
      await seedLearningModule(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('分类 3 条，首项字面就是「语言」', () async {
      final rows = await db
          .customSelect(
            'SELECT name, sort_order FROM learning_category ORDER BY sort_order, name',
          )
          .get();
      expect(rows.map((r) => r.data['name']).toList(), <String>[
        '语言',
        '诗词文学',
        '管理营销',
      ]);
      expect(rows.first.data['name'], '语言');
    });

    test('第一资源：标题 / 源路径 / 归属「语言」/ 总时长 = 50 × 30', () async {
      final material = await db
          .customSelect(
            'SELECT title, source, category_id, total_minutes FROM learning_material',
          )
          .getSingle();
      expect(material.data['title'], '100小词走天下');
      expect(material.data['source'], 'G:/study/100小词走天下·学习文档.md');
      expect(material.data['category_id'], learningSeedCategoryLanguageId);
      expect(material.data['total_minutes'], 1500);
    });

    test('50 个分节：Day 1–50 连续、标题以「Day N｜」开头、每节 30 分钟', () async {
      final rows = await db
          .customSelect(
            'SELECT title, minutes, sort_order FROM learning_section '
            'ORDER BY sort_order',
          )
          .get();
      expect(rows, hasLength(50));

      for (var i = 0; i < rows.length; i++) {
        final day = i + 1;
        final title = rows[i].data['title']! as String;
        expect(title, startsWith('Day $day｜'), reason: '第 $day 条标题不符');
        expect(rows[i].data['minutes'], 30);
        expect(rows[i].data['sort_order'], day);
      }

      // Day 30 在源文件里只有音频：标题用文件实际文本，不臆造词条。
      expect(
        rows[29].data['title'],
        'Day 30｜（无课件图片）',
      );
      expect(rows.first.data['title'], 'Day 1｜小词 break');
      expect(rows.last.data['title'], 'Day 50｜小词 happy');
    });

    test('种子 id 固定且与标题一一对应（换机器也一致）', () async {
      final rows = await db
          .customSelect('SELECT id FROM learning_section ORDER BY sort_order')
          .get();
      expect(rows.first.data['id'], 'lsec-seed-01');
      expect(rows[29].data['id'], 'lsec-seed-30');
      expect(rows.last.data['id'], 'lsec-seed-50');
      expect(rows.map((r) => r.data['id']).toSet(), hasLength(50));
    });
  });
}

// -----------------------------------------------------------------------------
// 辅助
// -----------------------------------------------------------------------------

/// 列签名：`名|类型|notnull=N|default=X|pk=N`（按 cid 物理顺序）。
Future<List<String>> _columnSignatures(
  ActLogDatabase db,
  String table,
) async {
  final rows = await db.customSelect('PRAGMA table_info("$table")').get();
  return rows
      .map(
        (r) =>
            '${r.data['name']}|${r.data['type']}'
            '|notnull=${r.data['notnull']}'
            '|default=${r.data['dflt_value']}'
            '|pk=${r.data['pk']}',
      )
      .toList();
}

Future<List<String>> _columnNames(ActLogDatabase db, String table) async {
  final rows = await db.customSelect('PRAGMA table_info("$table")').get();
  return rows.map((r) => r.data['name']! as String).toList();
}

Future<String> _tableSql(ActLogDatabase db, String table) async {
  final row = await db
      .customSelect(
        "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?",
        variables: <Variable<Object>>[Variable<String>(table)],
      )
      .getSingle();
  return row.data['sql']! as String;
}

Future<List<String>> _indexColumns(ActLogDatabase db, String name) async {
  final rows = await db.customSelect('PRAGMA index_info("$name")').get();
  return rows.map((r) => r.data['name']! as String).toList();
}

int _count(sqlite.Database db, String table) =>
    db.select('SELECT COUNT(*) AS c FROM "$table"').first['c']! as int;

/// 造一个真正的 v4 库：schema_v1.sql + v2/v3 实体 + start_date 列，user_version = 4。
Future<void> _buildV4Database(File file) async {
  // v2 / v3 实体的 CREATE 语句从 drift 建出来的库里抄（不手抄 DDL 文本）。
  final source = openInMemoryActLogDatabase();
  await source.customSelect('SELECT 1').get();
  final extraSql = <String>[];
  for (final name in <String>[
    'recurring_task',
    'recurring_occurrence',
    'idx_recurring_task_active',
    'idx_recurring_task_updated_at',
    'idx_recurring_occurrence_date',
    'idx_recurring_occurrence_updated_at',
    'goal',
    'goal_link',
    'idx_goal_kind_period',
    'idx_goal_parent',
    'idx_goal_domain',
    'idx_goal_link_goal',
    'idx_goal_link_target',
  ]) {
    final row = await source
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE name = ? AND sql IS NOT NULL",
          variables: <Variable<Object>>[Variable<String>(name)],
        )
        .getSingle();
    extraSql.add(row.data['sql']! as String);
  }
  await source.close();

  final raw = sqlite.sqlite3.open(file.path);
  for (final statement in splitSqlStatements(readSchemaV1Sql())) {
    raw.execute(statement);
  }
  for (final statement in extraSql) {
    raw.execute(statement);
  }
  // v4 的增量列。
  raw.execute('ALTER TABLE project_milestone ADD COLUMN start_date TEXT');

  raw.execute(
    "INSERT INTO todo (id, title, created_at, updated_at, origin_device_id) "
    "VALUES ('todo-v4', 'v4 待办', 1000, 1000, 'dev-test')",
  );
  raw.execute(
    "INSERT INTO goal (id, title, kind, created_at, updated_at, "
    "origin_device_id) "
    "VALUES ('goal-v4', 'v4 目标', 'yearly', 1000, 1000, 'dev-test')",
  );
  raw.execute(
    "INSERT INTO project (id, name, created_at, updated_at, origin_device_id) "
    "VALUES ('proj-v4', 'v4 项目', 1000, 1000, 'dev-test')",
  );
  raw.execute(
    "INSERT INTO project_milestone "
    "(id, project_id, title, target_date, note, start_date, created_at, "
    "updated_at, origin_device_id) "
    "VALUES ('ms-v4', 'proj-v4', 'v4 里程碑', '2026-11-15', '原样保留的备注', "
    "'2026-11-01', 1000, 1000, 'dev-test')",
  );
  raw.execute('PRAGMA user_version = 4');
  raw.close();
}