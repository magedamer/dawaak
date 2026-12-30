import 'package:sqlite3/sqlite3.dart';

class UserRepository {
  UserRepository(this.db);

  final Database db;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  bool isFavorite(String id) => db.select('SELECT 1 FROM favorites WHERE medicine_id = ?', [id]).isNotEmpty;

  void toggleFavorite(String id) {
    if (isFavorite(id)) {
      db.execute('DELETE FROM favorites WHERE medicine_id = ?', [id]);
    } else {
      db.execute('INSERT INTO favorites VALUES(?, ?)', [id, _now]);
    }
  }

  List<String> favoriteIds() => _ids('SELECT medicine_id FROM favorites ORDER BY created_at DESC');

  void markViewed(String id) => db.execute(
      'INSERT INTO recently_viewed(medicine_id, viewed_at) VALUES(?, ?) '
      'ON CONFLICT(medicine_id) DO UPDATE SET viewed_at = excluded.viewed_at, views = views + 1',
      [id, _now]);

  /// Only meaningful once the user has opened something repeatedly.
  List<String> mostViewedIds() =>
      _ids('SELECT medicine_id FROM recently_viewed WHERE views >= 3 ORDER BY views DESC LIMIT 4');

  List<String> recentIds() => _ids('SELECT medicine_id FROM recently_viewed ORDER BY viewed_at DESC LIMIT 8');

  void addSearch(String query) {
    final q = query.trim();
    if (q.length < 2) return;
    db.execute('INSERT OR REPLACE INTO search_history VALUES(?, ?)', [q, _now]);
  }

  List<String> searches() => _ids('SELECT query FROM search_history ORDER BY searched_at DESC LIMIT 10');

  void clearHistory() {
    db.execute('DELETE FROM search_history');
    db.execute('DELETE FROM recently_viewed');
  }

  String? setting(String key) =>
      db.select('SELECT value FROM app_settings WHERE key = ?', [key]).firstOrNull?['value'] as String?;

  void setSetting(String key, String value) =>
      db.execute('INSERT OR REPLACE INTO app_settings VALUES(?, ?)', [key, value]);

  List<String> _ids(String sql) => db.select(sql).map((r) => r.values.first as String).toList();
}
