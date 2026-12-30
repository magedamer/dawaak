"""Runs the app's real SQL against the real catalog. python3 -m unittest discover -s test"""
import hashlib, json, re, sqlite3, sys, tempfile, time, unittest
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT/'tool'))
from build_catalog import normalize, stable_id, classify
from prices_to_json import validate, publish

Q = dict(re.findall(r"const (k\w+) = r'''(.*?)''';", (ROOT/'lib/core/db/queries.dart').read_text(), re.S))
def sql(head, tail): return Q['kSelectSummary'] + Q[head] + Q['kJoins'] + Q[tail]
def fts(q): return ' '.join(f'"{t}"*' for t in q.split())

class Catalog(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.db = sqlite3.connect(f'file:{ROOT}/assets/data/catalog.db?mode=ro', uri=True)
    def search(self, text, kind=None, form=None, by_name=0):
        q = normalize(text)
        return self.db.execute(sql('kSearch','kSearchTail'), (fts(q), kind, form, q, by_name, 40, 0)).fetchall() if q else []
    def test_normalization_cases(self):
        for given, want in json.loads((ROOT/'test/normalize_cases.json').read_text()):
            self.assertEqual(normalize(given), want, given)
    def test_search_english_arabic_ingredient_company(self):
        for text in ['panadol', 'بانادول', 'paracetamol', 'hikma', 'PANADOL!!', 'p', 'pa']:
            self.assertTrue(self.search(text), text)
        self.assertTrue(self.search('panadol')[0][1].lower().startswith('panadol'))
    def test_hostile_input_does_not_raise(self):
        for text in ['"', '*', 'a OR b', 'NEAR(', "'; DROP TABLE medicines;--", '()', 'x' * 500]:
            self.search(text)
    def test_filters(self):
        rows = self.search('vitamin', kind='supplement', form='ORAL.SOLID')
        self.assertTrue(rows)
        self.assertTrue(all(r[4] == 'supplement' and r[8] == 'ORAL.SOLID' for r in rows))
    def test_search_speed(self):
        for text in ['a', 'panadol', 'بان']:
            start = time.perf_counter(); self.search(text); ms = (time.perf_counter()-start)*1000
            print(f'\n  {text!r}: {ms:.1f} ms', end='')
            self.assertLess(ms, 250)
    def test_fuzzy_query_finds_candidates(self):
        match = ' OR '.join(f'"panadl"'[1:-1][i:i+3].join('""') for i in range(4))
        rows = self.db.execute(sql('kFuzzy','kFuzzyTail'), (match, None, None)).fetchall()
        self.assertTrue(any('panadol' in r[5] for r in rows))
    def test_details_related_and_info(self):
        mid = self.search('panadol')[0][0]
        cur = self.db.execute(Q['kDetails'], (mid,)); row = dict(zip([c[0] for c in cur.description], cur.fetchone()))
        self.assertEqual(row['source_official'], 0)
        related = self.db.execute(sql('kSameIngredient','kSameIngredientTail'), (mid,)).fetchall()
        self.assertNotIn(mid, [r[0] for r in related])
        self.assertGreater(self.db.execute(Q['kDataInfo']).fetchone()[1], 20000)
        self.db.execute(sql('kBrowse','kBrowseTail'), (None, None, 41, 0)).fetchall()
    def test_integrity_and_no_unsourced_prices(self):
        self.assertEqual(self.db.execute('PRAGMA integrity_check').fetchone()[0], 'ok')
        self.assertEqual(self.db.execute('PRAGMA foreign_key_check').fetchall(), [])
        self.assertEqual(self.db.execute('SELECT count(*) FROM medicine_barcodes').fetchone()[0], 0)
    def test_stable_id_ignores_formatting(self):
        self.assertEqual(stable_id('Panadol  Extra','GSK','x'), stable_id('PANADOL EXTRA','gsk','X'))
    def test_classification(self):
        self.assertEqual(classify('SKIN CARE','TOPICAL','x'), 'cosmetic')
        self.assertEqual(classify('MULTIVITAMIN','ORAL.SOLID','x'), 'supplement')
        self.assertEqual(classify('.','UNKNOWN','x'), 'unclassified')
    def test_user_migrations_apply(self):
        block = (ROOT/'lib/core/db/queries.dart').read_text().split('kUserMigrations')[1]
        db = sqlite3.connect(':memory:')
        block = block.split('kByBarcode')[0]
        for statement in re.findall(r"'((?:CREATE|ALTER)[^']*)'", block): db.execute(statement)
        self.assertEqual(len(db.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'").fetchall()), 10)

class Prices(unittest.TestCase):
    row = {'medicine_id':'a','price':'10.5','currency':'EGP','effective_from':'2026-01-01',
           'verified_at':'2026-02-01','source':'s','source_url':'https://x.example/a'}
    def test_valid_row(self):
        self.assertEqual(validate([self.row], {'a'}, '2026-03-01')[0]['price'], 10.5)
    def test_each_bad_field_rejects_file(self):
        for k, v in [('medicine_id','z'),('price','0'),('price','abc'),('currency','USD'),('effective_from','1/1/2026'),
                     ('verified_at','2999-01-01'),('source',''),('source_url','http://x')]:
            with self.assertRaises(ValueError, msg=(k, v)):
                validate([self.row, {**self.row, 'effective_from':'2026-01-02', k: v}], {'a'}, '2026-03-01')
    def test_manifest_hash_matches_file(self):
        with tempfile.TemporaryDirectory() as d:
            m = publish(b'[]', 'prices.json', 0, 'https://h.example/p', 's', d)
            self.assertEqual(m['sha256'], hashlib.sha256((Path(d)/'prices.json').read_bytes()).hexdigest())
            self.assertTrue((Path(d)/'prices-manifest.json').exists())
    def test_current_price_ignores_future(self):
        db = sqlite3.connect(':memory:')
        db.execute(re.findall(r"'(CREATE TABLE IF NOT EXISTS medicine_price_history[^']*)'", (ROOT/'lib/core/db/queries.dart').read_text())[0])
        for date, price in [('2026-01-01', 1), ('2026-02-01', 2), ('2999-01-01', 3)]:
            db.execute('INSERT INTO medicine_price_history VALUES(?,?,?,?,?,?,?)', ('a', price, 'EGP', date, date, 's', 'u'))
        self.assertEqual(db.execute(Q['kCurrentPrice'], ('a', '2026-03-01')).fetchone()[1], 2)

if __name__ == '__main__': unittest.main()
