import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../core/db/database.dart';
import 'prices.dart';

/// Set at build time: --dart-define=PRICES_MANIFEST_URL=https://...
const kPricesManifestUrl = String.fromEnvironment('PRICES_MANIFEST_URL');
const kCatalogManifestUrl = String.fromEnvironment('CATALOG_MANIFEST_URL');

const _maxBytes = 120 * 1024 * 1024;
const _idle = Duration(seconds: 30);

class UpdateService {
  UpdateService(this.data);
  final AppDatabases data;

  Future<void> _download(Uri url, File target, void Function(double?) progress) async {
    if (url.scheme != 'https') throw const FormatException('https only');
    final client = HttpClient()..connectionTimeout = _idle;
    try {
      final response = await (await client.getUrl(url)).close().timeout(_idle);
      if (response.statusCode != 200) throw HttpException('HTTP ${response.statusCode}');
      final sink = target.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.timeout(_idle)) {
          received += chunk.length;
          if (received > _maxBytes) throw const FormatException('file too large');
          sink.add(chunk);
          progress(response.contentLength > 0 ? received / response.contentLength : null);
        }
      } finally {
        await sink.close();
      }
    } finally {
      client.close(force: true);
    }
  }

  Future<Manifest> manifest(String url) async {
    final file = File('${data.dir}/manifest.tmp');
    await _download(Uri.parse(url), file, (_) {});
    return Manifest.fromJson(jsonDecode(await file.readAsString()) as Map<String, dynamic>);
  }

  Future<List<int>> _verified(Manifest m, void Function(double?) progress) async {
    final file = File('${data.dir}/download.tmp');
    try {
      await _download(m.fileUrl, file, progress);
      final bytes = await file.readAsBytes();
      if (sha256.convert(bytes).toString() != m.sha256) throw const FormatException('SHA-256 mismatch');
      return bytes;
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
  }

  Future<String> updatePrices(void Function(double?) progress) async {
    final m = await manifest(kPricesManifestUrl);
    final repo = PriceRepository(data.prices);
    if (m.schemaVersion != 1) return 'يلزم تحديث التطبيق أولًا';
    if (!m.isNewerThan(repo.version()?['published_at'] as String?)) return 'الأسعار محدثة';
    final records = jsonDecode(utf8.decode(await _verified(m, progress))) as List<dynamic>;
    final count = repo.apply(
        records, m, (id) => data.catalog.select('SELECT 1 FROM medicines WHERE id = ?', [id]).isNotEmpty);
    return 'تم تحديث $count سعر';
  }

  /// Returns true when a new catalog is in place and the app must reopen it.
  Future<bool> updateCatalog(void Function(double?) progress) async {
    final m = await manifest(kCatalogManifestUrl);
    if (m.schemaVersion != 1 || !m.isNewerThan(AppDatabases.publishedAt(data.catalogPath))) return false;
    final staged = File('${data.catalogPath}.new');
    await staged.writeAsBytes(gzip.decode(await _verified(m, progress)), flush: true);
    try {
      validateCatalog(staged.path, m.recordCount);
    } catch (_) {
      staged.deleteSync();
      rethrow;
    }
    await File(data.catalogPath).copy(data.previousCatalogPath);
    await staged.rename(data.catalogPath); // atomic replace
    return true;
  }

  static void validateCatalog(String path, int expected) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      if (db.userVersion != 1) throw const FormatException('schema version');
      if (db.select('PRAGMA integrity_check').first.values.first != 'ok') throw const FormatException('corrupt');
      if (db.select('SELECT count(*) FROM medicines').first.values.first != expected) {
        throw const FormatException('record_count mismatch');
      }
      db.select("SELECT rowid FROM medicines_fts WHERE medicines_fts MATCH 'a*' LIMIT 1");
      db.select("SELECT published_at FROM data_versions WHERE kind = 'catalog'").first;
    } finally {
      db.close();
    }
  }

  bool get canRollback => File(data.previousCatalogPath).existsSync();

  Future<void> rollback() => File(data.previousCatalogPath).rename(data.catalogPath);
}
