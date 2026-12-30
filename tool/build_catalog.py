#!/usr/bin/env python3
"""Builds assets/data/catalog.db from the open CSV. Prices are deliberately not imported.
Usage: python3 -I tool/build_catalog.py <csv> --revision <git sha> --data-date 2026-06"""
import argparse, csv, hashlib, re, sqlite3, datetime, collections
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCHEMA_VERSION = 1

def normalize(s: str) -> str:
    """Mirror of lib/core/search/normalizer.dart (shared cases: test/normalize_cases.json)."""
    s = (s or '').lower()
    s = re.sub('[\u064b-\u065f\u0670\u0640]', '', s)
    s = s.translate(str.maketrans('أإآٱىةؤئ٠١٢٣٤٥٦٧٨٩', 'ااااي' 'هوي0123456789'))
    s = re.sub('[^0-9a-z\u0621-\u064a]+', ' ', s)
    s = re.sub(r'(?<=[0-9])(?=[a-z\u0621-\u064a])|(?<=[a-z\u0621-\u064a])(?=[0-9])', ' ', s)
    return ' '.join(s.split())

# Heuristic only: the source has no official product type. The UI labels it as estimated.
COSMETIC = re.compile(r'SKIN|HAIR|SOAP|SHAMPOO|COSMETIC|SUN ?BLOCK|SUNSCREEN|MASSAGE|ORAL CARE|DEODORANT|WHITENING|MOISTURI|PERFUME|VAGINAL CARE|BABY|LIP|EYE CARE|TOOTH|FOOT CARE|NAIL')
SUPPLEMENT = re.compile(r'VITAMIN|SUPPLEMENT|TONIC|MINERAL|NUTRITION|WEIGHT LOSS|ANTIOXIDANT')
def classify(drug_class, route, manufacturer):
    c = drug_class.upper().strip()
    if 'HERB' in c: return 'herbal'
    if COSMETIC.search(c) or route == 'SOAP' or 'COSMETIC' in manufacturer.upper(): return 'cosmetic'
    if SUPPLEMENT.search(c): return 'supplement'
    if not c.strip('.'): return 'unclassified'
    return 'medicine'

def stable_id(name_en, manufacturer, scientific):
    key = '|'.join(normalize(x) for x in (name_en, manufacturer, scientific))
    return 'eg-' + hashlib.sha256(key.encode()).hexdigest()[:16]

def build(csv_path, out, revision, data_date, barcodes=None):
    rows = list(csv.DictReader(open(csv_path, encoding='utf-8-sig')))
    out = Path(out); out.parent.mkdir(parents=True, exist_ok=True); out.unlink(missing_ok=True)
    db = sqlite3.connect(out)
    db.executescript((ROOT/'database/schema/catalog.sql').read_text(encoding='utf-8'))
    db.execute("INSERT INTO medicine_sources VALUES(1,?,?,?,0,?,?)", ('karem505/egyptian-drug-database',
        'https://github.com/karem505/egyptian-drug-database', 'CC0-1.0', data_date, revision))
    def ref(table, col, value):
        if not value: return None
        db.execute(f'INSERT OR IGNORE INTO {table}({col}) VALUES(?)', (value,))
        return db.execute(f'SELECT id FROM {table} WHERE {col}=?', (value,)).fetchone()[0]
    seen, skipped, count = set(), collections.Counter(), 0
    for r in rows:
        r = {k: ' '.join((v or '').split()) for k, v in r.items()}
        name = r['commercial_name_en']
        if not normalize(name): skipped['empty name'] += 1; continue
        mid = stable_id(name, r['manufacturer'], r['scientific_name'])
        if mid in seen: skipped['duplicate'] += 1; continue
        seen.add(mid)
        sci = r['scientific_name'].strip('. ')
        parts = sorted({p.strip() for p in sci.split('+') if p.strip(' .')})
        cls = r['drug_class'] if r['drug_class'].strip('. ') else ''
        nen, nar = normalize(name), normalize(r['commercial_name_ar'])
        rowid = db.execute('''INSERT INTO medicines(id,name_en,name_ar,scientific_name,kind,manufacturer_id,form_id,category_id,source_id,norm_en,norm_ar,ingredient_key)
            VALUES(?,?,?,?,?,?,?,?,1,?,?,?)''', (mid, name, r['commercial_name_ar'] or None, sci or None,
            classify(cls, r['route'], r['manufacturer']), ref('manufacturers','name',r['manufacturer']),
            ref('pharmaceutical_forms','code', r['route'] if r['route'] != 'UNKNOWN' else ''),
            ref('medicine_categories','name',cls), nen, nar, '+'.join(normalize(p) for p in parts))).lastrowid
        for p in parts:
            db.execute('INSERT OR IGNORE INTO medicine_ingredients VALUES(?,?)', (mid, ref('active_ingredients','name_en',p)))
        db.execute('INSERT INTO medicines_fts(rowid,name_en,name_ar,ingredient,manufacturer) VALUES(?,?,?,?,?)',
            (rowid, nen, nar, normalize(sci), normalize(r['manufacturer'])))
        db.execute('INSERT INTO medicines_trigram(rowid,names) VALUES(?,?)', (rowid, f'{nen} {nar}'))
        count += 1
    if barcodes:  # columns: barcode, medicine_id, source
        for r in csv.DictReader(open(barcodes, encoding='utf-8-sig')):
            code = r['barcode'].strip()
            if not re.fullmatch(r'[0-9]{8,14}', code) or not r['source'].strip():
                raise ValueError(f'invalid barcode row: {r}')
            db.execute('INSERT INTO medicine_barcodes(barcode,medicine_id,source) VALUES(?,?,?)', (code, r['medicine_id'], r['source']))
    now = datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds')
    db.execute("INSERT INTO data_versions VALUES('catalog',?,?,?,?)", (f'{data_date}-{revision[:7]}', SCHEMA_VERSION, now, count))
    db.execute('INSERT INTO data_import_logs(at,message) VALUES(?,?)', (now, f'imported={count} skipped={dict(skipped)}'))
    db.execute("INSERT INTO medicines_fts(medicines_fts) VALUES('optimize')")
    db.execute(f'PRAGMA user_version={SCHEMA_VERSION}')
    db.commit()
    assert not db.execute('PRAGMA foreign_key_check').fetchall()
    assert db.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    db.execute('VACUUM'); db.close()
    out.with_suffix('.version').write_text(now + '|' + hashlib.sha256(out.read_bytes()).hexdigest()[:16])
    return count, dict(skipped)

if __name__ == '__main__':
    a = argparse.ArgumentParser(); a.add_argument('csv'); a.add_argument('--revision', required=True); a.add_argument('--data-date', required=True)
    a.add_argument('--barcodes'); a.add_argument('--out', default=str(ROOT/'assets/data/catalog.db')); n = a.parse_args()
    print(build(n.csv, n.out, n.revision, n.data_date, n.barcodes))
