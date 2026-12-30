import 'package:sqlite3/sqlite3.dart';

typedef DbRow = Map<String, Object?>;

const kUserTables = [
  'favorites', 'recently_viewed', 'search_history', 'app_settings', 'user_medications',
  'medication_reminders', 'medication_history', 'prescriptions', 'prescription_items', 'user_barcodes',
];

/// Small CRUD layer over the user database. Table and column names come from
/// code or from the schema itself, never from user input.
class Store {
  Store(this.db);
  final Database db;

  List<DbRow> query(String sql, [List<Object?> args = const []]) =>
      db.select(sql, args).map((r) => DbRow.from(r)).toList();

  Set<String> columns(String table) =>
      db.select('PRAGMA table_info($table)').map((r) => r['name'] as String).toSet();

  int insert(String table, DbRow values) {
    final keys = values.keys.toList();
    db.execute('INSERT INTO $table(${keys.join(',')}) VALUES(${List.filled(keys.length, '?').join(',')})',
        [for (final k in keys) values[k]]);
    return db.lastInsertRowId;
  }

  /// Inserts when [id] is null, otherwise updates that row.
  int save(String table, int? id, DbRow values) {
    if (id == null) return insert(table, values);
    final keys = values.keys.toList();
    db.execute('UPDATE $table SET ${keys.map((k) => '$k = ?').join(',')} WHERE id = ?',
        [for (final k in keys) values[k], id]);
    return id;
  }

  void delete(String table, int id) => db.execute('DELETE FROM $table WHERE id = ?', [id]);

  T transaction<T>(T Function() body) {
    db.execute('BEGIN');
    try {
      final result = body();
      db.execute('COMMIT');
      return result;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  Map<String, List<DbRow>> dump() => {for (final t in kUserTables) t: query('SELECT * FROM $t')};

  /// All or nothing: a damaged backup leaves the current data untouched.
  void restore(Map<String, dynamic> tables) => transaction(() {
        for (final t in kUserTables.reversed) {
          db.execute('DELETE FROM $t');
        }
        for (final t in kUserTables) {
          final allowed = columns(t);
          for (final row in (tables[t] as List? ?? const [])) {
            final record = DbRow.from(row as Map);
            if (!record.keys.every(allowed.contains)) throw const FormatException('unknown column');
            insert(t, record);
          }
        }
      });
}
