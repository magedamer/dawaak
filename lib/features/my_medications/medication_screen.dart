import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/form.dart';
import '../../core/widgets/widgets.dart';
import '../medicines/medicine_picker.dart';
import '../reminders/notification_service.dart';
import '../reminders/reminder_actions.dart';
import '../reminders/reminder_screen.dart';
import 'medications_screen.dart';

/// Add or edit one medication, with its reminders and history.
class MedicationScreen extends ConsumerStatefulWidget {
  const MedicationScreen({super.key, this.id, this.medicineId, this.initialName});
  final int? id;
  final String? medicineId, initialName;

  @override
  ConsumerState<MedicationScreen> createState() => _MedicationScreenState();
}

class _MedicationScreenState extends ConsumerState<MedicationScreen> {
  final _name = TextEditingController();
  final _dose = TextEditingController();
  final _instructions = TextEditingController();
  final _count = TextEditingController();
  int? _id;
  String? _medicineId, _end;
  String _start = isoDate(DateTime.now());
  String _status = 'active';

  @override
  void initState() {
    super.initState();
    _id = widget.id;
    _medicineId = widget.medicineId;
    _name.text = widget.initialName ?? '';
    if (_id != null) {
      final r = ref.read(storeProvider).query('SELECT * FROM user_medications WHERE id = ?', [_id]).first;
      _name.text = r['name'] as String;
      _dose.text = (r['dose'] as String?) ?? '';
      _instructions.text = (r['instructions'] as String?) ?? '';
      _count.text = r['times_per_day']?.toString() ?? '';
      _medicineId = r['medicine_id'] as String?;
      _start = r['start_date'] as String;
      _end = r['end_date'] as String?;
      _status = r['status'] as String;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _dose, _instructions, _count]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _changed() async {
    ref.read(userRevisionProvider.notifier).bump();
    try {
      await NotificationService.instance.sync(ref.read(storeProvider));
    } catch (e) {
      if (mounted) showMessage(context, 'تعذرت جدولة التذكيرات: $e');
    }
  }

  Future<bool> _save() async {
    if (_name.text.trim().isEmpty) {
      showMessage(context, 'اكتب اسم الدواء');
      return false;
    }
    if (_end != null && _end!.compareTo(_start) < 0) {
      showMessage(context, 'تاريخ النهاية قبل تاريخ البداية');
      return false;
    }
    final count = int.tryParse(_count.text);
    final id = ref.read(storeProvider).save('user_medications', _id, {
      'medicine_id': _medicineId,
      'name': _name.text.trim(),
      'dose': _dose.text.trim(),
      'instructions': _instructions.text.trim(),
      'start_date': _start,
      'end_date': _end,
      'times_per_day': count != null && count > 0 ? count : null,
      'status': _status,
    });
    setState(() => _id = id);
    await _changed();
    return true;
  }

  Future<void> _editReminder(int? reminderId) async {
    if (_id == null && !await _save()) return;
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ReminderScreen(medicationId: _id!, id: reminderId)));
    await _changed();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(userRevisionProvider);
    final store = ref.watch(storeProvider);
    final reminders = store.query('SELECT * FROM medication_reminders WHERE medication_id = ?', [_id]);
    final history = store.query('SELECT * FROM medication_history WHERE medication_id = ? ORDER BY at DESC LIMIT 30', [_id]);
    const actions = {'taken': 'تم التناول', 'skipped': 'تخطي', 'snoozed': 'تأجيل'};
    return Scaffold(
      appBar: AppBar(title: Text(widget.id == null ? 'دواء جديد' : 'تعديل الدواء'), actions: [
        if (_id != null)
          IconButton(
            tooltip: 'حذف',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirm(context, 'حذف الدواء وتذكيراته وسجله؟')) return;
              store.delete('user_medications', _id!);
              await _changed();
              if (context.mounted) Navigator.pop(context);
            },
          ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        OutlinedButton.icon(
          icon: const Icon(Icons.search),
          label: const Text('اختيار من الدليل'),
          onPressed: () async {
            final m = await pickMedicine(context);
            if (m != null) {
              setState(() {
                _medicineId = m.id;
                _name.text = m.title;
              });
            }
          },
        ),
        const SizedBox(height: 12),
        field(_name, 'اسم الدواء'),
        field(_dose, 'الجرعة كما وصفها لك الطبيب'),
        field(_instructions, 'تعليمات الطبيب', lines: 3),
        field(_count, 'عدد مرات الاستخدام في اليوم', keyboard: TextInputType.number),
        DateField(label: 'تاريخ البداية', value: _start, onChanged: (v) => setState(() => _start = v!)),
        DateField(label: 'تاريخ النهاية', value: _end, optional: true, onChanged: (v) => setState(() => _end = v)),
        DropdownButtonFormField<String>(
          initialValue: _status,
          decoration: const InputDecoration(labelText: 'الحالة'),
          items: [for (final e in kStatusLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => _status = v!,
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () async {
            if (await _save() && context.mounted) showMessage(context, 'تم الحفظ');
          },
          child: const Text('حفظ'),
        ),
        const SectionTitle('التذكيرات'),
        if (reminders.isNotEmpty)
          FutureBuilder<bool>(
            future: NotificationService.instance.enabled(),
            builder: (context, snapshot) => snapshot.data == false
                ? Card(
                    child: ListTile(
                      leading: const Icon(Icons.notifications_off_outlined),
                      title: const Text('الإشعارات مغلقة، ولن يظهر أي تذكير'),
                      trailing: TextButton(
                        onPressed: () async {
                          await NotificationService.instance.requestPermissions();
                          if (mounted) await _changed();
                        },
                        child: const Text('تفعيل'),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        for (final r in reminders)
          Card(
            child: ListTile(
              title: Text('${r['times']}'.replaceAll(',', '  ')),
              subtitle: Text(describeReminder(r)),
              onTap: () => _editReminder(r['id'] as int),
              leading: Switch(
                value: r['enabled'] == 1,
                onChanged: (on) async {
                  store.save('medication_reminders', r['id'] as int, {'enabled': on ? 1 : 0});
                  await _changed();
                },
              ),
              trailing: IconButton(
                  tooltip: 'تسجيل جرعة',
                  icon: const Icon(Icons.task_alt),
                  onPressed: () => showDoseActions(context, ref, r['id'] as int, null)),
            ),
          ),
        TextButton.icon(
            onPressed: () => _editReminder(null), icon: const Icon(Icons.alarm_add), label: const Text('إضافة تذكير')),
        if (history.isNotEmpty) const SectionTitle('السجل'),
        for (final h in history)
          ListTile(
            dense: true,
            title: Text(actions[h['action']]!),
            subtitle: Text('${h['at']}'.substring(0, 16).replaceAll('T', '  ')),
          ),
      ]),
    );
  }
}
