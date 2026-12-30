/// Must stay identical to normalize() in tool/build_catalog.py
/// (shared cases: test/normalize_cases.json).
String normalizeSearch(String input) {
  var s = input.toLowerCase().replaceAll(RegExp('[\u064b-\u065f\u0670\u0640]'), '');
  const from = 'أإآٱىةؤئ٠١٢٣٤٥٦٧٨٩';
  const to = 'اااايهوي0123456789';
  final b = StringBuffer();
  for (final c in s.split('')) {
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  s = b.toString().replaceAll(RegExp('[^0-9a-z\u0621-\u064a]+'), ' ');
  s = s.replaceAll(RegExp('(?<=[0-9])(?=[a-z\u0621-\u064a])|(?<=[a-z\u0621-\u064a])(?=[0-9])'), ' ');
  return s.trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// FTS5 prefix query. Input is normalized first, so no FTS operator survives.
String ftsPrefixQuery(String normalized) =>
    normalized.split(' ').where((t) => t.isNotEmpty).map((t) => '"$t"*').join(' ');

Set<String> trigrams(String s) => {for (var i = 0; i + 3 <= s.length; i++) s.substring(i, i + 3)};

int editDistance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, i);
    for (var j = 1; j <= b.length; j++) {
      final sub = prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
      final del = prev[j] + 1, ins = cur[j - 1] + 1;
      cur[j] = sub < del ? (sub < ins ? sub : ins) : (del < ins ? del : ins);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Smallest distance between the query's first word and any word of [name].
int typoDistance(String query, String name) {
  final q = query.split(' ').first;
  var best = q.length;
  for (final w in name.split(' ')) {
    final d = editDistance(q, w);
    if (d < best) best = d;
  }
  return best;
}
