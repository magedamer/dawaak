import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/store.dart';
import '../../core/providers.dart';
import '../../core/widgets/widgets.dart';
import '../prescriptions/prescriptions_screen.dart';
import 'medication_screen.dart';

const kStatusLabels = {'active': 'حالية', 'paused': 'متوقفة', 'archived': 'الأرشيف'};

class MedicationsScreen extends ConsumerStatefulWidget {
  const MedicationsScreen({super.key});

  @override
  ConsumerState<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends ConsumerState<MedicationsScreen> {
  String _status = 'active';

  void _open(DbRow? record) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => MedicationScreen(id: record?['id'] as int?)));

  @override
  Widget build(BuildContext context) {
    ref.watch(userRevisionProvider);
    final rows = ref.watch(storeProvider).query('SELECT * FROM user_medications WHERE status = ? ORDER BY name', [_status]);
    return Scaffold(
      appBar: AppBar(title: const Text('أدويتي'), actions: [
        TextButton.icon(
          onPressed: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrescriptionsScreen())),
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('الروشتات'),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          heroTag: 'add-medication',
          onPressed: () => _open(null),
          icon: const Icon(Icons.add),
          label: const Text('إضافة دواء')),
      body: Column(children: [
        SegmentedButton<String>(
          segments: [for (final e in kStatusLabels.entries) ButtonSegment(value: e.key, label: Text(e.value))],
          selected: {_status},
          onSelectionChanged: (s) => setState(() => _status = s.first),
        ),
        Expanded(
          child: rows.isEmpty
              ? const EmptyState(
                  icon: Icons.medication_outlined,
                  title: 'لا توجد أدوية هنا',
                  message: 'أضف دواءك من الدليل أو اكتبه بنفسك، ثم أنشئ له تذكيرًا.')
              : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
                  for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          leading: const Icon(Icons.medication_outlined),
                          title: Text('${r['name']}'),
                          subtitle: Text([r['dose'], r['instructions']].whereType<String>().join(' · ')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _open(r),
                        ),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }
}
