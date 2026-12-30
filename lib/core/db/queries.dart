// All SQL lives here; test/test_catalog.py runs these exact strings.

const kSelectSummary = r'''
SELECT m.id, m.name_en, m.name_ar, m.scientific_name, m.kind, m.norm_en, m.norm_ar,
       mf.name AS manufacturer, f.code AS form
''';

const kJoins = r'''
LEFT JOIN manufacturers mf ON mf.id = m.manufacturer_id
LEFT JOIN pharmaceutical_forms f ON f.id = m.form_id
''';

const kBrowse = r'''
FROM medicines m
''';

const kBrowseTail = r'''
WHERE (?1 IS NULL OR m.kind = ?1) AND (?2 IS NULL OR f.code = ?2)
ORDER BY m.norm_en LIMIT ?3 OFFSET ?4
''';

const kSearch = r'''
FROM medicines_fts JOIN medicines m ON m.rowid = medicines_fts.rowid
''';

// ?1 match, ?2 kind, ?3 form, ?4 normalized query, ?5 sort by name, ?6 limit, ?7 offset
const kSearchTail = r'''
WHERE medicines_fts MATCH ?1 AND (?2 IS NULL OR m.kind = ?2) AND (?3 IS NULL OR f.code = ?3)
ORDER BY
  CASE WHEN ?5 = 1 THEN 0 ELSE NOT (m.norm_en LIKE ?4 || '%' OR m.norm_ar LIKE ?4 || '%') END,
  CASE WHEN ?5 = 1 THEN 0 ELSE bm25(medicines_fts, 10.0, 10.0, 4.0, 1.0) END,
  m.norm_en
LIMIT ?6 OFFSET ?7
''';

const kFuzzy = r'''
FROM medicines_trigram JOIN medicines m ON m.rowid = medicines_trigram.rowid
''';

const kFuzzyTail = r'''
WHERE medicines_trigram MATCH ?1 AND (?2 IS NULL OR m.kind = ?2) AND (?3 IS NULL OR f.code = ?3)
ORDER BY rank LIMIT 300
''';

const kDetails = r'''
SELECT m.*, mf.name AS manufacturer, f.code AS form, c.name AS category,
       s.name AS source_name, s.url AS source_url, s.official AS source_official, s.data_date AS source_date
FROM medicines m
LEFT JOIN manufacturers mf ON mf.id = m.manufacturer_id
LEFT JOIN pharmaceutical_forms f ON f.id = m.form_id
LEFT JOIN medicine_categories c ON c.id = m.category_id
JOIN medicine_sources s ON s.id = m.source_id
WHERE m.id = ?1
''';

const kBarcodes = r'''
SELECT barcode FROM medicine_barcodes WHERE medicine_id = ?1
''';

const kSameIngredient = r'''
FROM medicines m
''';

const kSameIngredientTail = r'''
WHERE m.ingredient_key = (SELECT ingredient_key FROM medicines WHERE id = ?1)
  AND m.ingredient_key <> '' AND m.id <> ?1
ORDER BY m.norm_en LIMIT 50
''';

const kDataInfo = r'''
SELECT v.version, v.record_count, v.published_at, s.name, s.url, s.license, s.data_date
FROM data_versions v, medicine_sources s WHERE v.kind = 'catalog'
''';

/// User database migrations; index + 1 is the version. Append only.
const kUserMigrations = <List<String>>[
  [
    'CREATE TABLE favorites(medicine_id TEXT PRIMARY KEY, created_at INTEGER NOT NULL)',
    'CREATE TABLE recently_viewed(medicine_id TEXT PRIMARY KEY, viewed_at INTEGER NOT NULL)',
    'CREATE TABLE search_history(query TEXT PRIMARY KEY, searched_at INTEGER NOT NULL)',
    'CREATE TABLE app_settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  ],
  [
    'ALTER TABLE recently_viewed ADD COLUMN views INTEGER NOT NULL DEFAULT 1',

    """CREATE TABLE user_medications(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      medicine_id TEXT,
      name TEXT NOT NULL CHECK(length(trim(name)) > 0),
      dose TEXT,
      instructions TEXT,
      start_date TEXT NOT NULL,
      end_date TEXT,
      times_per_day INTEGER CHECK(times_per_day > 0),
      status TEXT NOT NULL DEFAULT 'active'
        CHECK(status IN ('active', 'paused', 'archived'))
    )""",

    """CREATE TABLE medication_reminders(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      medication_id INTEGER NOT NULL
        REFERENCES user_medications(id) ON DELETE CASCADE,
      kind TEXT NOT NULL
        CHECK(kind IN ('daily', 'weekly', 'interval')),
      times TEXT NOT NULL,
      weekdays TEXT,
      interval_days INTEGER,
      anchor_date TEXT NOT NULL,
      enabled INTEGER NOT NULL DEFAULT 1
    )""",

    """CREATE TABLE medication_history(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      medication_id INTEGER NOT NULL
        REFERENCES user_medications(id) ON DELETE CASCADE,
      reminder_id INTEGER,
      scheduled_at TEXT,
      action TEXT NOT NULL
        CHECK(action IN ('taken', 'skipped', 'snoozed')),
      at TEXT NOT NULL
    )""",

    """CREATE TABLE prescriptions(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL CHECK(length(trim(title)) > 0),
      doctor TEXT,
      date TEXT NOT NULL,
      notes TEXT,
      image TEXT
    )""",

    """CREATE TABLE prescription_items(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      prescription_id INTEGER NOT NULL
        REFERENCES prescriptions(id) ON DELETE CASCADE,
      medicine_id TEXT,
      name TEXT NOT NULL,
      note TEXT
    )""",

    'CREATE TABLE user_barcodes(barcode TEXT PRIMARY KEY, medicine_id TEXT NOT NULL)',
  ],
];

const kByBarcode = r'''
SELECT medicine_id FROM medicine_barcodes WHERE barcode = ?1
''';

const kPriceSchema = <String>[
  'CREATE TABLE IF NOT EXISTS medicine_price_history(medicine_id TEXT NOT NULL, price REAL NOT NULL CHECK(price > 0), currency TEXT NOT NULL, effective_from TEXT NOT NULL, verified_at TEXT NOT NULL, source TEXT NOT NULL, source_url TEXT NOT NULL, PRIMARY KEY(medicine_id, effective_from, source))',
  'CREATE TABLE IF NOT EXISTS data_versions(kind TEXT PRIMARY KEY, version TEXT NOT NULL, published_at TEXT NOT NULL, record_count INTEGER NOT NULL)',
];

/// Latest price already in effect on ?2; future prices are not "current".
const kCurrentPrice = r'''
SELECT * FROM medicine_price_history WHERE medicine_id = ?1 AND effective_from <= ?2
ORDER BY effective_from DESC, verified_at DESC LIMIT 1
''';
