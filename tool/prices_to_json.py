#!/usr/bin/env python3
"""CSV or XLSX -> prices.json + manifest.json, validated against the catalog.
python3 -I tool/prices_to_json.py prices.csv --base-url https://host/path --source "..." --out dist"""
import argparse, csv, datetime, hashlib, json, re, sqlite3
from pathlib import Path

COLUMNS = ['medicine_id', 'price', 'currency', 'effective_from', 'verified_at', 'source', 'source_url']
ROOT = Path(__file__).resolve().parent.parent

def read(path):
    if str(path).lower().endswith('.xlsx'):
        from openpyxl import load_workbook  # pip install openpyxl
        rows = load_workbook(path, read_only=True, data_only=True).active.iter_rows(values_only=True)
        head = [str(h).strip() for h in next(rows)]
        def cell(v): return v.strftime('%Y-%m-%d') if hasattr(v, 'strftime') else ('' if v is None else str(v))
        return [{h: cell(v) for h, v in zip(head, r)} for r in rows if any(v is not None for v in r)]
    return list(csv.DictReader(open(path, encoding='utf-8-sig')))

def validate(rows, known_ids, today=None):
    today = today or datetime.date.today().isoformat()
    out, errors, seen = [], [], set()
    for line, r in enumerate(rows, 2):
        r = {k: str(r.get(k) or '').strip() for k in COLUMNS}
        bad = []
        if r['medicine_id'] not in known_ids: bad.append('unknown medicine_id')
        try:
            price = float(r['price'])
            if not 0 < price < 1e7: bad.append('price out of range')
        except ValueError: price = 0; bad.append('price is not a number')
        if r['currency'] != 'EGP': bad.append('currency must be EGP')
        for k in ('effective_from', 'verified_at'):
            try: datetime.date.fromisoformat(r[k])
            except ValueError: bad.append(f'{k} must be YYYY-MM-DD')
        if r['verified_at'] > today: bad.append('verified_at is in the future')
        if not r['source']: bad.append('source is required')
        if not r['source_url'].startswith('https://'): bad.append('source_url must be https')
        key = (r['medicine_id'], r['effective_from'], r['source'])
        if key in seen: bad.append('duplicate row')
        seen.add(key)
        if bad: errors.append(f'line {line}: ' + ', '.join(bad))
        else: out.append({**r, 'price': price})
    if errors: raise ValueError('\n'.join(errors))
    if not out: raise ValueError('no rows')
    return out

def publish(data: bytes, name, count, base_url, source, out):
    if not base_url.startswith('https://'): raise ValueError('base url must be https')
    out = Path(out); out.mkdir(parents=True, exist_ok=True)
    now = datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds')
    (out/name).write_bytes(data)
    manifest = {'version': now[:19].replace(':', '').replace('-', ''), 'published_at': now,
        'file_url': f"{base_url.rstrip('/')}/{name}", 'sha256': hashlib.sha256(data).hexdigest(),
        'record_count': count, 'data_source': source, 'schema_version': 1}
    (out/f'{Path(name).stem.split(".")[0]}-manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding='utf-8')
    return manifest

if __name__ == '__main__':
    a = argparse.ArgumentParser(); a.add_argument('input'); a.add_argument('--base-url', required=True)
    a.add_argument('--source', required=True); a.add_argument('--out', default='dist')
    a.add_argument('--catalog', default=str(ROOT/'assets/data/catalog.db')); n = a.parse_args()
    ids = {r[0] for r in sqlite3.connect(n.catalog).execute('SELECT id FROM medicines')}
    try: records = validate(read(n.input), ids)
    except ValueError as e: raise SystemExit(f'Rejected:\n{e}')
    publish(json.dumps(records, ensure_ascii=False).encode(), 'prices.json', len(records), n.base_url, n.source, n.out)
    print(f'{len(records)} prices written to {n.out}/')
