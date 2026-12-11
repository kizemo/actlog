// =============================================================================
// core_db · 测试辅助：读取并解析权威 DDL（docs/schema_v1.sql）
// =============================================================================
// 只读工具，不含任何断言逻辑。
// =============================================================================

import 'dart:io';

/// 权威 DDL 的仓库相对路径。
const String schemaV1RelativePath = 'docs/schema_v1.sql';

/// 读取 docs/schema_v1.sql 全文。
///
/// 测试的工作目录是包目录（packages/core_db），因此按 ../ 逐级向上找。
String readSchemaV1Sql() {
  final candidates = <String>[
    schemaV1RelativePath,
    '../$schemaV1RelativePath',
    '../../$schemaV1RelativePath',
  ];
  for (final candidate in candidates) {
    final file = File(candidate);
    if (file.existsSync()) {
      return file.readAsStringSync();
    }
  }
  throw StateError('找不到 $schemaV1RelativePath，试过：${candidates.join(', ')}');
}

/// 把 SQL 文件切成可执行语句（去掉 `--` 行注释）。
List<String> splitSqlStatements(String sql) {
  final withoutComments = sql
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('--'))
      .join('\n');
  return withoutComments
      .split(';')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
}

/// 从 CREATE TABLE 语句里抽出具名约束：名字 → 约束体（空白归一化）。
///
/// 约束体的边界是**下一个具名约束的起点**（最后一条到表定义的右括号为止），
/// 不能靠括号深度判断：`FOREIGN KEY (col) REFERENCES t (id)` 的括号在约束中途
/// 就闭合了。旧实现会让每条约束体一直吞到表尾，导致表尾追加约束时前面所有
/// 约束的 body 一起变化（v11 给 reminder 追加两条 CHECK 时就踩到了）。
Map<String, String> parseNamedConstraints(String createSql) {
  final result = <String, String>{};
  final pattern = RegExp(r'CONSTRAINT\s+([A-Za-z_][A-Za-z0-9_]*)');
  final matches = pattern.allMatches(createSql).toList();
  final tableEnd = createSql.lastIndexOf(')');
  for (var i = 0; i < matches.length; i++) {
    final match = matches[i];
    final name = match.group(1)!;
    var start = match.end;
    while (start < createSql.length && createSql[start].trim().isEmpty) {
      start++;
    }
    final end = i + 1 < matches.length
        ? matches[i + 1].start
        : (tableEnd > start ? tableEnd : createSql.length);
    var body = createSql.substring(start, end).trim();
    if (body.endsWith(',')) {
      body = body.substring(0, body.length - 1).trimRight();
    }
    result[name] = normalizeSql(body);
  }
  return result;
}

/// 取某个具名 CHECK 约束里 `IN (...)` 的全部取值。
///
/// 找不到约束或约束里没有 IN 列表时抛 [StateError]（测试里等于红灯）。
Set<String> checkValues(String sql, String constraintName) {
  final start = sql.indexOf('CONSTRAINT $constraintName');
  if (start < 0) {
    throw StateError('schema_v1.sql 里找不到约束 $constraintName');
  }
  final segment = sql.substring(start);
  final nextConstraint = segment.indexOf('CONSTRAINT ', 1);
  final scope = nextConstraint < 0 ? segment : segment.substring(0, nextConstraint);

  final inMatch = RegExp(r'IN\s*\(([^)]*)\)').firstMatch(scope);
  if (inMatch == null) {
    throw StateError('约束 $constraintName 里没有 IN (...) 取值列表');
  }
  return RegExp(r"'([^']*)'")
      .allMatches(inMatch.group(1)!)
      .map((m) => m.group(1)!)
      .toSet();
}

/// 空白归一化：连续空白折叠成一个空格，并去掉「逗号前空格」。
String normalizeSql(String sql) {
  return sql
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'\s+,'), ',')
      .trim();
}
