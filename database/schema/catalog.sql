PRAGMA foreign_keys = ON;
CREATE TABLE manufacturers(id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);
CREATE TABLE pharmaceutical_forms(id INTEGER PRIMARY KEY, code TEXT NOT NULL UNIQUE);
CREATE TABLE medicine_categories(id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);
CREATE TABLE medicine_sources(id INTEGER PRIMARY KEY, name TEXT NOT NULL, url TEXT NOT NULL,
  license TEXT NOT NULL, official INTEGER NOT NULL CHECK(official IN (0,1)), data_date TEXT NOT NULL, revision TEXT NOT NULL);
CREATE TABLE medicines(
  rowid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
  name_en TEXT NOT NULL CHECK(length(name_en)>0), name_ar TEXT, scientific_name TEXT,
  kind TEXT NOT NULL CHECK(kind IN ('medicine','supplement','herbal','cosmetic','unclassified')),
  concentration TEXT, concentration_unit TEXT, pack_size TEXT, unit_count INTEGER,
  country TEXT, registrant TEXT, registration_status TEXT, registration_number TEXT, verified_at TEXT,
  manufacturer_id INTEGER REFERENCES manufacturers(id),
  form_id INTEGER REFERENCES pharmaceutical_forms(id),
  category_id INTEGER REFERENCES medicine_categories(id),
  source_id INTEGER NOT NULL REFERENCES medicine_sources(id),
  norm_en TEXT NOT NULL, norm_ar TEXT NOT NULL, ingredient_key TEXT NOT NULL);
CREATE INDEX ix_med_kind ON medicines(kind, norm_en);
CREATE INDEX ix_med_form ON medicines(form_id, norm_en);
CREATE INDEX ix_med_name ON medicines(norm_en);
CREATE INDEX ix_med_ingredient ON medicines(ingredient_key);
CREATE TABLE active_ingredients(id INTEGER PRIMARY KEY, name_en TEXT NOT NULL UNIQUE, name_ar TEXT);
CREATE TABLE medicine_ingredients(medicine_id TEXT NOT NULL REFERENCES medicines(id) ON DELETE CASCADE,
  ingredient_id INTEGER NOT NULL REFERENCES active_ingredients(id), PRIMARY KEY(medicine_id, ingredient_id));
CREATE TABLE medicine_barcodes(barcode TEXT PRIMARY KEY, gtin TEXT, medicine_id TEXT NOT NULL REFERENCES medicines(id) ON DELETE CASCADE, source TEXT NOT NULL);
CREATE TABLE medicine_synonyms(medicine_id TEXT NOT NULL REFERENCES medicines(id) ON DELETE CASCADE, term TEXT NOT NULL, PRIMARY KEY(medicine_id, term));
CREATE TABLE data_versions(kind TEXT PRIMARY KEY, version TEXT NOT NULL, schema_version INTEGER NOT NULL, published_at TEXT NOT NULL, record_count INTEGER NOT NULL);
CREATE TABLE data_import_logs(id INTEGER PRIMARY KEY, at TEXT NOT NULL, message TEXT NOT NULL);
CREATE VIRTUAL TABLE medicines_fts USING fts5(name_en, name_ar, ingredient, manufacturer, prefix='1 2 3', tokenize='unicode61 remove_diacritics 2');
CREATE VIRTUAL TABLE medicines_trigram USING fts5(names, tokenize='trigram');
