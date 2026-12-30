import 'dart:io';
import 'dart:typed_data';

import 'package:dawaak/core/db/database.dart';
import 'package:dawaak/core/db/queries.dart';
import 'package:dawaak/core/db/store.dart';
import 'package:dawaak/features/backup/backup.dart';
import 'package:dawaak/features/data_updates/prices.dart';
import 'package:dawaak/features/data_updates/update_service.dart';
import 'package:dawaak/features/reminders/schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

Store newStore() {
  final db = sqlite3.openInMemory();
  AppDatabases.migrate(db);
  return Store(db);
}

int addMedication(Store s, String name) =>
    s.insert('user_medications', {'name': name, 'start_date': '2026-01-01'});

void main() {
  group('reminders', () {
    Reminder make(String kind, {Set<int> days = const {}, int every = 1, DateTime? end}) => Reminder(
        id: 1,
        kind: kind,
        times: const ['20:00', '08:00'],
        weekdays: days,
        intervalDays: every,
        anchor: DateTime(2026, 1, 1),
        start: DateTime(2026, 1, 1),
        end: end);

    test('daily is ordered and strictly after now', () {
      expect(make('daily').next(DateTime(2026, 1, 1, 8), limit: 2),
          [DateTime(2026, 1, 1, 20), DateTime(2026, 1, 2, 8)]);
    });
    test('weekly uses only chosen days', () {
      final r = make('weekly', days: {DateTime.monday});
      expect(r.next(DateTime(2026, 1, 1), limit: 1).single.weekday, DateTime.monday);
    });
    test('interval counts calendar days', () {
      expect(make('interval', every: 3).next(DateTime(2026, 1, 1, 21), limit: 1).single, DateTime(2026, 1, 4, 8));
    });
    test('stops after the end date', () {
      final r = make('daily', end: DateTime(2026, 1, 2));
      expect(r.next(DateTime(2026, 1, 1), limit: 50).length, 4);
      expect(r.repeatsForever(DateTime(2026, 1, 1)), isFalse);
    });
  });

  group('medications and backup', () {
    test('deleting a medication removes its reminders', () {
      final s = newStore();
      final id = addMedication(s, 'x');
      s.insert('medication_reminders',
          {'medication_id': id, 'kind': 'daily', 'times': '08:00', 'anchor_date': '2026-01-01'});
      s.delete('user_medications', id);
      expect(s.query('SELECT * FROM medication_reminders'), isEmpty);
    });
    test('blank names are rejected', () {
      expect(() => addMedication(newStore(), '  '), throwsA(isA<SqliteException>()));
    });
    test('prescriptions keep their items', () {
      final s = newStore();
      final id = s.insert('prescriptions', {'title': 't', 'date': '2026-01-01'});
      s.insert('prescription_items', {'prescription_id': id, 'name': 'x'});
      expect(s.query('SELECT * FROM prescription_items').single['name'], 'x');
    });
    test('encrypted backup round trip; wrong password changes nothing', () async {
      final dir = Directory.systemTemp.createTempSync().path;
      final source = newStore();
      addMedication(source, 'x');
      final bytes = await createBackup(source, dir, 'password-1');
      final target = newStore();
      addMedication(target, 'keep');
      await expectLater(restoreBackup(target, dir, 'password-2', bytes), throwsA(anything));
      await expectLater(restoreBackup(target, dir, 'password-1', Uint8List(10)), throwsFormatException);
      expect(target.query('SELECT name FROM user_medications').single['name'], 'keep');
      await restoreBackup(target, dir, 'password-1', bytes);
      expect(target.query('SELECT name FROM user_medications').single['name'], 'x');
    });
  });

  group('updates', () {
    Manifest manifest(int count) => Manifest.fromJson({
          'version': '1', 'published_at': '2026-02-01T00:00:00+00:00', 'file_url': 'https://h.example/p.json',
          'sha256': 'ab', 'record_count': count, 'data_source': 's', 'schema_version': 1,
        });
    Map<String, dynamic> price(String id) => {
          'medicine_id': id, 'price': 10, 'currency': 'EGP', 'effective_from': '2026-01-01',
          'verified_at': '2026-01-02', 'source': 's', 'source_url': 'https://h.example',
        };

    test('one unknown id rejects the whole price file', () {
      final db = sqlite3.openInMemory();
      for (final sql in kPriceSchema) {
        db.execute(sql);
      }
      final repo = PriceRepository(db);
      expect(() => repo.apply([price('a'), price('zz')], manifest(2), (id) => id == 'a'), throwsFormatException);
      expect(repo.current('a'), isNull);
      expect(repo.apply([price('a')], manifest(1), (_) => true), 1);
      expect(repo.current('a')!['price'], 10);
    });
    test('corrupt and wrong-count catalogs are refused', () {
      final bad = File('${Directory.systemTemp.createTempSync().path}/bad.db')..writeAsStringSync('not sqlite');
      expect(() => UpdateService.validateCatalog(bad.path, 1), throwsA(anything));
      expect(() => UpdateService.validateCatalog('assets/data/catalog.db', 1), throwsFormatException);
    });
    test('non-https files are refused', () {
      expect(
          () => Manifest.fromJson({
                'version': '1', 'published_at': '2026-01-01', 'file_url': 'http://h/p', 'sha256': 'a',
                'record_count': 0, 'data_source': 's', 'schema_version': 1,
              }),
          throwsFormatException);
    });
  });
}
