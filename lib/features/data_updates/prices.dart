import 'package:sqlite3/sqlite3.dart';

import '../../core/db/queries.dart';
import '../../core/widgets/form.dart';

class PriceRepository {
  PriceRepository(this.db);
  final Database db;

  Row? current(String medicineId) =>
      db.select(kCurrentPrice, [medicineId, isoDate(DateTime.now())]).firstOrNull;

  Row? version() => db.select("SELECT * FROM data_versions WHERE kind = 'prices'").firstOrNull;

  /// Validates every record first; one bad record rejects the whole file.
  /// Older prices stay in the table as history.
  int apply(List<dynamic> records, Manifest manifest, bool Function(String id) knownId) {
    if (records.length != manifest.recordCount) throw const FormatException('record_count mismatch');
    final today = isoDate(DateTime.now());
    final date = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    final rows = <List<Object?>>[];
    for (final raw in records) {
      final r = raw as Map<String, dynamic>;
      final id = r['medicine_id'], price = r['price'], from = r['effective_from'];
      final verified = r['verified_at'], source = r['source'], url = r['source_url'];
      if (id is! String || !knownId(id)) throw FormatException('unknown medicine_id: $id');
      if (price is! num || price <= 0 || r['currency'] != 'EGP') throw FormatException('bad price for $id');
      if (from is! String || !date.hasMatch(from)) throw FormatException('bad effective_from for $id');
      if (verified is! String || !date.hasMatch(verified) || verified.compareTo(today) > 0) {
        throw FormatException('bad verified_at for $id');
      }
      if (source is! String || source.trim().isEmpty || url is! String || !url.startsWith('https://')) {
        throw FormatException('missing source for $id');
      }
      rows.add([id, price.toDouble(), 'EGP', from, verified, source, url]);
    }
    db.execute('BEGIN');
    try {
      for (final row in rows) {
        db.execute('INSERT OR REPLACE INTO medicine_price_history VALUES(?,?,?,?,?,?,?)', row);
      }
      db.execute("INSERT OR REPLACE INTO data_versions VALUES('prices', ?, ?, ?)",
          [manifest.version, manifest.publishedAt, rows.length]);
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
    return rows.length;
  }
}

class Manifest {
  Manifest.fromJson(Map<String, dynamic> j)
      : version = j['version'] as String,
        publishedAt = j['published_at'] as String,
        fileUrl = Uri.parse(j['file_url'] as String),
        sha256 = (j['sha256'] as String).toLowerCase(),
        recordCount = j['record_count'] as int,
        dataSource = j['data_source'] as String,
        schemaVersion = j['schema_version'] as int {
    if (fileUrl.scheme != 'https') throw const FormatException('file_url must be https');
    DateTime.parse(publishedAt);
  }

  final String version, publishedAt, sha256, dataSource;
  final Uri fileUrl;
  final int recordCount, schemaVersion;

  /// ISO timestamps in the same UTC format sort as text.
  bool isNewerThan(String? localPublishedAt) =>
      localPublishedAt == null || publishedAt.compareTo(localPublishedAt) > 0;
}
