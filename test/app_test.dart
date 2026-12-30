import 'dart:convert';
import 'dart:io';

import 'package:dawaak/core/db/database.dart';
import 'package:dawaak/core/search/normalizer.dart';
import 'package:dawaak/features/favorites/user_repository.dart';
import 'package:dawaak/features/medicines/medicine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('normalization matches the shared cases', () {
    final cases = jsonDecode(File('test/normalize_cases.json').readAsStringSync()) as List;
    for (final c in cases.cast<List>()) {
      expect(normalizeSearch(c[0] as String), c[1], reason: c[0] as String);
    }
  });

  group('catalog', () {
    late Database db;
    late MedicineRepository repo;
    setUpAll(() {
      db = sqlite3.open('assets/data/catalog.db', mode: OpenMode.readOnly);
      repo = MedicineRepository(db);
    });
    tearDownAll(() => db.close());

    test('finds by English, Arabic and ingredient', () {
      for (final q in ['panadol', 'بانادول', 'paracetamol']) {
        expect(repo.search(SearchFilter(query: q)).items, isNotEmpty, reason: q);
      }
    });

    test('a typo gives results marked approximate', () {
      final r = repo.search(const SearchFilter(query: 'panadlo'));
      expect(r.approximate, isTrue);
      expect(r.items.any((m) => m.nameEn.toLowerCase().contains('panadol')), isTrue);
    });

    test('punctuation only and operators are safe', () {
      expect(repo.search(const SearchFilter(query: '"*(')).items, isEmpty);
      repo.search(const SearchFilter(query: 'a OR NEAR('));
    });

    test('pages and reports more', () {
      final r = repo.search(const SearchFilter());
      expect(r.items.length, MedicineRepository.pageSize);
      expect(r.hasMore, isTrue);
    });

    test('unknown ids are skipped and details are null', () {
      expect(repo.byIds(['gone']), isEmpty);
      expect(repo.details('gone'), isNull);
    });
  });

  group('user data', () {
    late Database db;
    late UserRepository user;
    setUp(() {
      db = sqlite3.openInMemory();
      AppDatabases.migrate(db);
      user = UserRepository(db);
    });
    tearDown(() => db.close());

    test('favorites toggle and survive a repeated migration', () {
      user.toggleFavorite('a');
      AppDatabases.migrate(db);
      expect(user.favoriteIds(), ['a']);
      user.toggleFavorite('a');
      expect(user.favoriteIds(), isEmpty);
    });

    test('history can be cleared without touching favorites', () {
      user
        ..toggleFavorite('a')
        ..addSearch('panadol')
        ..markViewed('a')
        ..clearHistory();
      expect(user.searches(), isEmpty);
      expect(user.recentIds(), isEmpty);
      expect(user.favoriteIds(), ['a']);
    });
  });
}
