import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show Variable;

void main() async {
  final FluxLogDatabase db = openInMemoryFluxLogDatabase();
  final rows = await db.customSelect('SELECT 1 AS one').get();
  print('PROBE_OK rows=' + rows.length.toString());
  await db.close();
}
