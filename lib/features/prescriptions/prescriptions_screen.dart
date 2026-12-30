import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/search/normalizer.dart';
import '../../core/widgets/form.dart';
import '../../core/widgets/widgets.dart';
import 'prescription_screen.dart';

class PrescriptionsScreen extends ConsumerStatefulWidget {
  const PrescriptionsScreen({super.key});

  @override
  ConsumerState<PrescriptionsScreen> createState() => _PrescriptionsScreenState();
}

class _PrescriptionsScreenState extends ConsumerState<PrescriptionsScreen> {
  String _query = '';
  DateTimeRange? _range;

  void _open(int? id) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => PrescriptionScreen(id: id)));

  @override
  Widget build(BuildContext context) {
    ref.watch(userRevisionProvider);
    final q = normalizeSearch(_query);
    final rows = ref.watch(storeProvider).query('SELECT * FROM prescriptions ORDER BY date DESC').where((r) {
      final date = r['date'] as String;
      if (_range != null &&
          (date.compareTo(isoDate(_range!.start)) < 0 || date.compareTo(isoDate(_range!.end)) > 0)) {
        return false;
      }
      return normalizeSearch('${r['title']} ${r['doctor'] ?? ''} ${r['notes'] ?? ''}').contains(q);
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('الروشتات'), actions: [
        IconButton(
          tooltip: _range == null ? 'تصفية بالتاريخ' : 'إلغاء التصفية',
          icon: Icon(_range == null ? Icons.date_range : Icons.filter_alt_off),
          onPressed: () async {
            final range = _range != null
                ? null
                : await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime(2100));
            setState(() => _range = range);
          },
        ),
      ]),
      floatingActionButton: FloatingActionButton(
          heroTag: 'add-prescription', tooltip: 'روشتة جديدة', onPressed: () => _open(null), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(hintText: 'بحث', prefixIcon: Icon(Icons.search))),
        const SizedBox(height: 12),
        for (final r in rows)
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text('${r['title']}'),
              subtitle: Text([r['date'], r['doctor']].whereType<String>().where((s) => s.isNotEmpty).join(' · ')),
              onTap: () => _open(r['id'] as int),
            ),
          ),
        if (rows.isEmpty)
          const EmptyState(
              icon: Icons.receipt_long_outlined, title: 'لا توجد روشتات', message: 'احفظ روشتاتك وصورها على هاتفك.'),
      ]),
    );
  }
}
