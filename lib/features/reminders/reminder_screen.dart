import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/store.dart';
import '../../core/providers.dart';
import '../../core/widgets/form.dart';
import 'notification_service.dart';

const kDayLabels = {6: 'السبت', 7: 'الأحد', 1: 'الإثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة'};

String describeReminder(DbRow r) => switch (r['kind']) {
      'weekly' => ('${r['weekdays']}').split(',').map((d) => kDayLabels[int.tryParse(d)]).join('، '),
      'interval' => 'كل ${r['interval_days']} أيام',
      _ => 'يوميًا',
    };

class ReminderScreen extends ConsumerStatefulWidget {
  const ReminderScreen({super.key, required this.medicationId, this.id});
  final int medicationId;
  final int? id;

  @override
  ConsumerState<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends ConsumerState<ReminderScreen> {
  String _kind = 'daily';
  final _times = <String>{};
  final _days = <int>{};
  final _interval = TextEditingController(text: '2');
  String _anchor = isoDate(DateTime.now());

  @override
  void initState() {
    super.initState();
    if (widget.id == null) return;
    final r = ref.read(storeProvider).query('SELECT * FROM medication_reminders WHERE id = ?', [widget.id]).first;
    _kind = r['kind'] as String;
    _times.addAll((r['times'] as String).split(','));
    _days.addAll('${r['weekdays'] ?? ''}'.split(',').map(int.tryParse).whereType<int>());
    _interval.text = '${r['interval_days'] ?? 2}';
    _anchor = r['anchor_date'] as String;
  }

  @override
  void dispose() {
    _interval.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final every = int.tryParse(_interval.text) ?? 0;
    if (_times.isEmpty || (_kind == 'weekly' && _days.isEmpty) || (_kind == 'interval' && every < 2)) {
      showMessage(context, 'أضف وقتًا واحدًا على الأقل وأكمل التكرار');
      return;
    }
    ref.read(storeProvider).save('medication_reminders', widget.id, {
      'medication_id': widget.medicationId,
      'kind': _kind,
      'times': (_times.toList()..sort()).join(','),
      'weekdays': _days.join(','),
      'interval_days': _kind == 'interval' ? every : null,
      'anchor_date': _anchor,
    });
    final allowed = await NotificationService.instance.requestPermissions();
    if (!mounted) return;
    if (!allowed) showMessage(context, 'الإشعارات غير مسموحة، فلن يظهر التذكير');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('التذكير'), actions: [
          if (widget.id != null)
            IconButton(
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                ref.read(storeProvider).delete('medication_reminders', widget.id!);
                Navigator.pop(context);
              },
            ),
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'daily', label: Text('يومي')),
              ButtonSegment(value: 'weekly', label: Text('أسبوعي')),
              ButtonSegment(value: 'interval', label: Text('كل عدة أيام')),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 16),
          if (_kind == 'weekly')
            Wrap(spacing: 8, children: [
              for (final e in kDayLabels.entries)
                FilterChip(
                    label: Text(e.value),
                    selected: _days.contains(e.key),
                    onSelected: (on) => setState(() => on ? _days.add(e.key) : _days.remove(e.key))),
            ]),
          if (_kind == 'interval') ...[
            field(_interval, 'كل كم يوم؟', keyboard: TextInputType.number),
            DateField(label: 'أول يوم', value: _anchor, onChanged: (v) => setState(() => _anchor = v!)),
          ],
          Wrap(spacing: 8, children: [
            for (final t in _times.toList()..sort())
              InputChip(label: Text(t), onDeleted: () => setState(() => _times.remove(t))),
            ActionChip(
              avatar: const Icon(Icons.add),
              label: const Text('إضافة وقت'),
              onPressed: () async {
                final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                if (t != null) {
                  setState(() => _times.add(
                      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}'));
                }
              },
            ),
          ]),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('حفظ التذكير')),
        ]),
      );
}
