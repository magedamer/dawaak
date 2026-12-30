#!/usr/bin/env python3
"""catalog.db -> catalog.db.gz + catalog-manifest.json
python3 tool/publish_catalog.py --base-url https://host/path --source "..." """
import argparse, gzip, sqlite3
from pathlib import Path
from prices_to_json import publish, ROOT

a = argparse.ArgumentParser(); a.add_argument('--base-url', required=True); a.add_argument('--source', required=True)
a.add_argument('--out', default='dist'); a.add_argument('--catalog', default=str(ROOT/'assets/data/catalog.db')); n = a.parse_args()
db = sqlite3.connect(n.catalog)
count = db.execute('SELECT count(*) FROM medicines').fetchone()[0]
published = db.execute("SELECT published_at FROM data_versions WHERE kind='catalog'").fetchone()[0]
m = publish(gzip.compress(Path(n.catalog).read_bytes()), 'catalog.db.gz', count, n.base_url, n.source, n.out)
# The app compares manifest and database timestamps, so they must match.
path = Path(n.out)/'catalog-manifest.json'
path.write_text(path.read_text(encoding='utf-8').replace(m['published_at'], published), encoding='utf-8')
print(path)
