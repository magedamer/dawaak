import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/data_updates/prices.dart';
import '../features/favorites/user_repository.dart';
import '../features/medicines/medicine.dart';
import 'db/database.dart';
import 'db/store.dart';

final databasesProvider = FutureProvider<AppDatabases>(
  (ref) async {
    final databases = await AppDatabases.open();
    ref.onDispose(databases.close);
    return databases;
  },
  retry: (_, _) => null, // show the error screen instead of retrying silently
);

/// Only read below the boot gate in main.dart, where the databases exist.
final medicinesProvider =
    Provider((ref) => MedicineRepository(ref.watch(databasesProvider).requireValue.catalog));
final userProvider = Provider((ref) => UserRepository(ref.watch(databasesProvider).requireValue.user));

/// Bumped after any write to user data so lists rebuild.
class UserRevision extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final userRevisionProvider = NotifierProvider<UserRevision, int>(UserRevision.new);

class TabIndex extends Notifier<int> {
  @override
  int build() => 0;
  void go(int i) => state = i;
}

final tabProvider = NotifierProvider<TabIndex, int>(TabIndex.new);

class Filter extends Notifier<SearchFilter> {
  @override
  SearchFilter build() => const SearchFilter();
  void apply(SearchFilter f) => state = f;
}

final filterProvider = NotifierProvider<Filter, SearchFilter>(Filter.new);

class ThemeSetting extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final saved = ref.watch(userProvider).setting('theme');
    return ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
  }

  void choose(ThemeMode mode) {
    ref.read(userProvider).setSetting('theme', mode.name);
    state = mode;
  }
}

final themeProvider = NotifierProvider<ThemeSetting, ThemeMode>(ThemeSetting.new);

final appDataProvider = Provider((ref) => ref.watch(databasesProvider).requireValue);
final pricesProvider = Provider((ref) => PriceRepository(ref.watch(appDataProvider).prices));
final storeProvider = Provider((ref) => Store(ref.watch(appDataProvider).user));
