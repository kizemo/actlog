// =============================================================================
// core_db · 迁移框架
// =============================================================================
// 权威 DDL：docs/schema_v1.sql（FROZEN @ P0-D2）。
//
// onCreate 做什么：
//   drift 会把 lib/src/tables.dart 的 TableDef 渲染成 CREATE TABLE / CREATE INDEX
//   语句并执行。tables.dart 是 schema_v1.sql 的逐字段转写，所以 onCreate 产生的
//   库结构与 schema_v1.sql **等价**。这份等价性不是靠人眼保证，而是由
//   test/schema_consistency_test.dart 拿两个真实库逐项比对（表/列/约束/索引）。
//
// 回滚策略（SQLite 没有真正的 down migration）：
//   SQLite 不支持 DROP COLUMN / 改约束，drift 的 alterTable 走的是
//   「建临时表 → 拷数据 → 换名」，那是**升级**手段，不是回滚手段。
//   因此本项目**不做 down migration**，回滚策略是「恢复快照」：
//     1. core_backup 在每日/每周/手动时点生成快照（snapshot_meta 记录索引）；
//     2. 需要回滚时，用最新快照文件整库替换当前库文件；
//     3. 回滚后重跑 PRAGMA integrity_check，并把 sync_state.cursor 归零，
//        让同步从快照之后重新拉取。
//   若将来确实需要「迁移脚本」形式的回滚，位置约定在
//   [rollbackScriptPath]，当前为占位（P0 只有一个版本，无历史迁移可回滚）。
//
// 连接级 PRAGMA（foreign_keys 等）**不在** beforeOpen 里设：
//   SQLite 的 foreign_keys 是连接级开关，且在事务内设置无效；
//   真正的设置点在 connection.dart 的 setup 回调（连接建立时执行）。
// =============================================================================

import 'package:drift/drift.dart';

/// 当前 schema 版本。
///
/// schema v1 = 14 张表（权威 DDL：docs/schema_v1.sql，已 FROZEN）。
/// schema v2 = v1 + 2 张循环任务表（recurring_task / recurring_occurrence）。
/// schema v3 = v2 + 2 张目标表（goal / goal_link）。
/// schema v4 = v3 + `project_milestone.start_date`（可空 TEXT，纯加列，不新增表）。
/// schema v5 = v4 + 5 张学习表（learning_category / learning_material /
///             learning_section / learning_plan / learning_session），纯新增表。
/// schema v6 = v5 + `learning_material` 的 4 列（favorite / source_url /
///             downloaded_path / downloaded_at），纯加列，**不加表**。
/// 改动结构 = 版本号 +1 + 迁移分支，不允许原地改既有表的定义。
const int currentSchemaVersion = 6;

/// v2 新增的 schema 实体（两张表 + 各自的索引）。
///
/// 升级分支按名字**精确**挑出这些实体，其余 14 张表与 25 个索引一字不动。
/// 名字与 `tables.dart` 的 `@TableIndex` / `tableName` 逐字对应 ——
/// 改名会静默跳过建索引，因此 `test/migration_test.dart` 断言了 v1 → v2
/// 升级后这两张表的索引确实存在。
const Set<String> schemaV2EntityNames = <String>{
  'recurring_task',
  'recurring_occurrence',
  'idx_recurring_task_active',
  'idx_recurring_task_updated_at',
  'idx_recurring_occurrence_date',
  'idx_recurring_occurrence_updated_at',
};

/// v3 新增的 schema 实体（两张表 + 五个偏索引）。
///
/// 与 v2 同款纪律：**索引名必须逐字**写在这里，否则升级后的库会缺索引
/// （`Migrator.createTable` 不建索引，只有 `createAll` 才会遍历索引实体）。
///
/// 五个偏索引对应 `tables.dart` 里 `Goal` / `GoalLink` 上的 `@TableIndex.sql`：
///   · idx_goal_kind_period  ON goal (kind, period_start)
///   · idx_goal_parent        ON goal (parent_id)
///   · idx_goal_domain        ON goal (domain, kind)
///   · idx_goal_link_goal     ON goal_link (goal_id)
///   · idx_goal_link_target   ON goal_link (target_type, target_id)
/// 五者都带 `WHERE deleted_at IS NULL`（软删墓碑不进索引）。
const Set<String> schemaV3EntityNames = <String>{
  'goal',
  'goal_link',
  'idx_goal_kind_period',
  'idx_goal_parent',
  'idx_goal_domain',
  'idx_goal_link_goal',
  'idx_goal_link_target',
};

/// v5 新增的 schema 实体（五张学习表 + 六个索引）。
///
/// 与 v2 / v3 同款纪律：索引名必须**逐字**写在这里，否则升级后的库会缺索引
/// （`Migrator.createTable` 不建索引，只有 `createAll` 才会遍历索引实体）。
///
/// 六个索引对应 `tables.dart` 里学习五表的 `@TableIndex`：
///   · idx_learning_category_sort      ON learning_category (sort_order, name)
///   · idx_learning_material_category  ON learning_material (category_id, sort_order)
///   · idx_learning_section_material   ON learning_section (material_id, sort_order)
///   · idx_learning_plan_status        ON learning_plan (status, material_id)
///   · idx_learning_session_plan_day   ON learning_session (plan_id, day)
///   · idx_learning_session_day_status ON learning_session (day, status)
/// 学习表没有 `deleted_at`，因此这些索引**不带** WHERE 子句（与 v3 的偏索引不同）。
const Set<String> schemaV5EntityNames = <String>{
  'learning_category',
  'learning_material',
  'learning_section',
  'learning_plan',
  'learning_session',
  'idx_learning_category_sort',
  'idx_learning_material_category',
  'idx_learning_section_material',
  'idx_learning_plan_status',
  'idx_learning_session_plan_day',
  'idx_learning_session_day_status',
};

/// v6 新增的**列名**（`learning_material` 的 4 列）。
///
/// v6 **不新增任何 schema 实体**（表 / 索引都不加），所以没有
/// `schemaV6EntityNames` 可言 —— 实体集合与 v5 逐字相同。
/// 这里登记的是「v6 要给 `learning_material` 加哪几列」，迁移分支按名挑列，
/// 避免把「加列」误做成「重建表」。
const Set<String> schemaV6ColumnNames = <String>{
  'favorite',
  'source_url',
  'downloaded_path',
  'downloaded_at',
};

/// 权威 DDL 文件路径（仓库相对路径）。
const String schemaV1SqlPath = 'docs/schema_v1.sql';

/// 回滚脚本约定位置（占位，当前无历史迁移可回滚）。
const String rollbackScriptPath = 'docs/migrations/rollback_v1.sql';

/// 构造迁移策略。
///
/// [beforeOpenHook] 在库打开后、第一条业务查询前执行（可选，默认不做任何事）。
MigrationStrategy buildMigrationStrategy({
  Future<void> Function()? beforeOpenHook,
}) {
  return MigrationStrategy(
    // 空库 → v1：按 tables.dart 的 TableDef 建全部表与索引。
    onCreate: (Migrator m) async {
      await m.createAll();
    },

    // 老库 → 新版本。
    //
    // v0 = 尚无正式发布版本的历史空库（结构上等同于空库），因此 v0 → v2
    // 直接建全表即可，不需要搬数据。
    // v1 → v2 是**增量**迁移：只补两张循环任务表，既有 14 张表的数据一行不动。
    // v2 → v3 同理：只补两张目标表。
    // v3 → v4 只加 `project_milestone.start_date` 一列（`Migrator.addColumn`，
    // 即 `ALTER TABLE ... ADD COLUMN`），不重建表、既有行数据原样保留。
    // v4 → v5 只补五张学习表与它们的六个索引，既有 18 张表一行不动。
    // v5 → v6 只给 `learning_material` 加 4 列（同样走 `Migrator.addColumn`），
    // 不重建表、不加表、不动 v5 的 10 个既有列与既有行。
    //
    // 为什么不早退：早退会让「v1 → v3」这种跨版本的升级**跳过 v2 那一步**
    // （结果就是库里没有 recurring_task 表，却已经标成 v3）。所以这里改成
    // 「按版本逐段补」，每段都补齐后再往下走。
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 1 && to >= 1) {
        await m.createAll();
        return;
      }
      var upgraded = false;
      if (from < 2 && to >= 2) {
        // 注意：`Migrator.createTable` **不建索引** —— 只有 `createAll` 才会
        // 遍历 `Index` 实体。所以这里按 entityName 精确挑出 v2 实体（两张表 +
        // 四个索引）逐个 create()，否则升级后的库会缺索引。
        await _createEntities(m, schemaV2EntityNames);
        upgraded = true;
      }
      if (from < 3 && to >= 3) {
        await _createEntities(m, schemaV3EntityNames);
        upgraded = true;
      }
      if (from < 4 && to >= 4) {
        // 只加一列：`ALTER TABLE project_milestone ADD COLUMN start_date TEXT`。
        // 表与列都按名字从 schema 实体里取：`Migrator.database` 的静态类型是
        // `GeneratedDatabase`，拿不到 `projectMilestone` 这种具名 getter。
        final table = _schemaTable(m, 'project_milestone');
        await m.addColumn(
          table,
          table.$columns.firstWhere((c) => c.$name == 'start_date'),
        );
        upgraded = true;
      }
      if (from < 5 && to >= 5) {
        // 纯新增表：五张学习表 + 六个索引，逐个按名字建。
        await _createEntities(m, schemaV5EntityNames);
        upgraded = true;
      }
      if (from < 6 && to >= 6) {
        // 纯加列：给 `learning_material` 补 4 列（ALTER TABLE ADD COLUMN）。
        await _addLearningMaterialMetaColumns(m);
        upgraded = true;
      }
      if (!upgraded) {
        throw StateError('未实现的迁移路径：v$from → v$to');
      }
    },

    // 打开后、第一条业务查询前的钩子。
    beforeOpen: (OpeningDetails details) async {
      await beforeOpenHook?.call();
    },
  );
}

/// 按实体名精确建出若干 schema 实体（表 + 索引）。
///
/// 为什么不能直接用 `m.createAll()`：那会把**所有**表重建一遍，
/// 而升级路径只允许新增实体、既有表一行不动。
///
/// 为什么必须显式列出索引：`Migrator.createTable` 只建表，
/// 索引是独立的 schema 实体，漏掉就静默无索引（计划 §14 风险 R-A）。
Future<void> _createEntities(Migrator m, Set<String> entityNames) async {
  for (final entity in m.database.allSchemaEntities) {
    if (entityNames.contains(entity.entityName)) {
      await m.create(entity);
    }
  }
}

/// 按表名从已注册的 schema 实体里取出表定义（供 `Migrator` 的列级操作使用）。
TableInfo _schemaTable(Migrator m, String name) {
  for (final entity in m.database.allSchemaEntities) {
    if (entity is TableInfo && entity.entityName == name) {
      return entity;
    }
  }
  throw StateError('schema 里没有表 $name');
}

/// v6 增量：给 `learning_material` 加 4 列（纯 `ALTER TABLE ... ADD COLUMN`）。
///
/// 纪律：
///   · **不重建表** —— drift 的 `alterTable` 走「建临时表 → 拷数据 → 换名」，
///     那是重手段；这里用 `Migrator.addColumn`（= `ALTER TABLE ... ADD COLUMN`），
///     与 v4 的 `project_milestone.start_date` 同款。
///   · **不动 v5 的 10 个既有列，也不删既有行** —— ADD COLUMN 只追加。
///   · **幂等** —— 已存在的列直接跳过，于是「加了一半」的库（列加了但
///     `user_version` 还没落 6）再开一次也不会炸在 "duplicate column name"。
Future<void> _addLearningMaterialMetaColumns(Migrator m) async {
  final table = _schemaTable(m, 'learning_material');
  final existing = await _existingColumnNames(m, 'learning_material');
  for (final column in table.$columns) {
    if (!schemaV6ColumnNames.contains(column.$name)) {
      continue;
    }
    if (existing.contains(column.$name)) {
      continue;
    }
    await m.addColumn(table, column);
  }
}

/// 读一张表**当前**库里已有的列名（`PRAGMA table_info`）。
Future<Set<String>> _existingColumnNames(Migrator m, String table) async {
  final rows = await m.database.customSelect('PRAGMA table_info("$table")').get();
  return rows.map((r) => r.data['name']! as String).toSet();
}
