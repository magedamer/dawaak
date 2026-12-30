import 'package:sqlite3/sqlite3.dart';

import '../../core/db/queries.dart';
import '../../core/search/normalizer.dart';

const kKindLabels = {
  'medicine': 'أدوية',
  'supplement': 'فيتامينات ومكملات',
  'herbal': 'مستحضرات عشبية',
  'cosmetic': 'عناية وتجميل',
  'unclassified': 'غير مصنف',
};

const kFormLabels = {
  'ORAL.SOLID': 'فموي صلب',
  'ORAL.LIQUID': 'فموي سائل',
  'TOPICAL': 'موضعي',
  'INJECTION': 'حقن',
  'EFF': 'فوار',
  'SPRAY': 'بخاخ',
  'EYE': 'للعين',
  'EAR': 'للأذن',
  'VAGINAL': 'مهبلي',
  'RECTAL': 'شرجي',
  'MOUTH': 'للفم',
  'SOAP': 'صابون',
};

class Medicine {
  Medicine.fromRow(Row r)
      : id = r['id'] as String,
        nameEn = r['name_en'] as String,
        nameAr = r['name_ar'] as String?,
        scientificName = r['scientific_name'] as String?,
        kind = r['kind'] as String,
        manufacturer = r['manufacturer'] as String?,
        form = r['form'] as String?;

  final String id, nameEn, kind;
  final String? nameAr, scientificName, manufacturer, form;

  String get title => nameAr ?? nameEn;
}

class SearchFilter {
  const SearchFilter({this.query = '', this.kind, this.form, this.sortByName = false});

  final String query;
  final String? kind, form;
  final bool sortByName;

  SearchFilter copyWith({String? query, String? Function()? kind, String? Function()? form, bool? sortByName}) =>
      SearchFilter(
        query: query ?? this.query,
        kind: kind == null ? this.kind : kind(),
        form: form == null ? this.form : form(),
        sortByName: sortByName ?? this.sortByName,
      );
}

class SearchResult {
  const SearchResult(this.items, {this.approximate = false, this.hasMore = false});

  final List<Medicine> items;

  /// True when nothing matched exactly and these are typo-tolerant guesses.
  final bool approximate;
  final bool hasMore;
}

class MedicineRepository {
  MedicineRepository(this.db);

  final Database db;
  static const pageSize = 40;

  SearchResult search(SearchFilter f, {int limit = pageSize}) {
    final q = normalizeSearch(f.query);
    if (q.isEmpty) {
      // Punctuation-only input is not the same as an empty search box.
      if (f.query.trim().isNotEmpty) return const SearchResult([]);
      return _page(db.select('$kSelectSummary $kBrowse $kJoins $kBrowseTail', [f.kind, f.form, limit + 1, 0]), limit);
    }
    final rows = db.select('$kSelectSummary $kSearch $kJoins $kSearchTail',
        [ftsPrefixQuery(q), f.kind, f.form, q, f.sortByName ? 1 : 0, limit + 1, 0]);
    if (rows.isNotEmpty) return _page(rows, limit);
    return _fuzzy(q, f);
  }

  SearchResult _page(ResultSet rows, int limit) =>
      SearchResult(rows.take(limit).map(Medicine.fromRow).toList(), hasMore: rows.length > limit);

  SearchResult _fuzzy(String q, SearchFilter f) {
    final word = q.split(' ').first;
    if (word.length < 4) return const SearchResult([]);
    final match = trigrams(word).map((t) => '"$t"').join(' OR ');
    final rows = db.select('$kSelectSummary $kFuzzy $kJoins $kFuzzyTail', [match, f.kind, f.form]);
    final maxDistance = word.length >= 7 ? 2 : 1;
    final scored = <(int, Row)>[];
    for (final r in rows) {
      final en = typoDistance(word, r['norm_en'] as String);
      final ar = typoDistance(word, r['norm_ar'] as String);
      final d = en < ar ? en : ar;
      if (d <= maxDistance) scored.add((d, r));
    }
    scored.sort((a, b) => a.$1.compareTo(b.$1));
    return SearchResult(scored.take(30).map((e) => Medicine.fromRow(e.$2)).toList(), approximate: scored.isNotEmpty);
  }

  Row? details(String id) => db.select(kDetails, [id]).firstOrNull;

  List<String> barcodes(String id) => db.select(kBarcodes, [id]).map((r) => r['barcode'] as String).toList();

  List<Medicine> sameIngredient(String id) => db
      .select('$kSelectSummary $kSameIngredient $kJoins $kSameIngredientTail', [id])
      .map(Medicine.fromRow)
      .toList();

  /// Keeps the order of [ids]; ids no longer in the catalog are skipped.
  List<Medicine> byIds(List<String> ids) {
    final result = <Medicine>[];
    for (final id in ids) {
      final rows = db.select('$kSelectSummary $kBrowse $kJoins WHERE m.id = ?', [id]);
      if (rows.isNotEmpty) result.add(Medicine.fromRow(rows.first));
    }
    return result;
  }

  String? idByBarcode(String code) => db.select(kByBarcode, [code]).firstOrNull?['medicine_id'] as String?;

  Row dataInfo() => db.select(kDataInfo).first;
}
