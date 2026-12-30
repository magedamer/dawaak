import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'queries.dart';

/// The read-only catalog and the user's data are separate files, so replacing
/// the catalog can never touch favorites or history.
class AppDatabases {
  AppDatabases(this.catalog, this.user, this.prices, this.dir);

  final Database catalog;
  final Database user;
  final Database prices;
  final String dir;

  String get catalogPath => p.join(dir, 'catalog.db');
  String get previousCatalogPath => p.join(dir, 'catalog.prev.db');

  void close() {
    catalog.close();
    user.close();
    prices.close();
  }

  static Future<AppDatabases> open() async {
    final dir = (await getApplicationSupportDirectory()).path;
    // "published_at|hash" of the catalog bundled with this app build.
    final version = (await rootBundle.loadString('assets/data/catalog.version')).trim();
    final file = File(p.join(dir, 'catalog.db'));
    final marker = File(p.join(dir, 'catalog.version'));
    final seen = marker.existsSync() ? marker.readAsStringSync() : null;
    if (!file.existsSync() || seen != version) {
      // An app upgrade must not replace a newer downloaded catalog.
      if (!file.existsSync() || version.split('|').first.compareTo(publishedAt(file.path)) > 0) {
        final data = await rootBundle.load('assets/data/catalog.db');
        // Write then rename: an interrupted copy never leaves a half database.
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
        await tmp.rename(file.path);
      }
      await marker.writeAsString(version, flush: true);
    }
    final catalog = sqlite3.open(file.path, mode: OpenMode.readOnly);
    final user = sqlite3.open(p.join(dir, 'user.db'));
    migrate(user);
    final prices = sqlite3.open(p.join(dir, 'prices.db'));
    for (final sql in kPriceSchema) {
      prices.execute(sql);
    }
    return AppDatabases(catalog, user, prices, dir);
  }

  static String publishedAt(String path) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      return db.select("SELECT published_at FROM data_versions WHERE kind = 'catalog'").first['published_at'] as String;
    } finally {
      db.close();
    }
  }

  static void migrate(Database db) {
    db.execute('PRAGMA foreign_keys = ON');
    for (var v = db.userVersion; v < kUserMigrations.length; v++) {
      db.execute('BEGIN');
      try {
        for (final sql in kUserMigrations[v]) {
          db.execute(sql);
        }
        db.userVersion = v + 1;
        db.execute('COMMIT');
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
  }
}
