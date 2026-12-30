import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'notification_service.dart';

/// Records what the user says happened; nothing is assumed automatically.
Future<void> showDoseActions(BuildContext context, WidgetRef ref, int reminderId, String? scheduledAt) async {
  final store = ref.read(storeProvider);
  final rows = store.query('''SELECT r.medication_id, m.name, m.dose FROM medication_reminders r
      JOIN user_medications m ON m.id = r.medication_id WHERE r.id = ?''', [reminderId]);
  if (rows.isEmpty) return;
  final row = rows.first;
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text('${row['name']}'), subtitle: Text('${row['dose'] ?? ''}')),
        for (final (key, label, icon) in const [
          ('taken', 'تناولته', Icons.check_circle_outline),
          ('snoozed', 'ذكرني بعد 10 دقائق', Icons.snooze),
          ('skipped', 'تخطيت الجرعة', Icons.cancel_outlined),
        ])
          ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(c, key)),
      ]),
    ),
  );
  if (action == null) return;
  store.insert('medication_history', {
    'medication_id': row['medication_id'],
    'reminder_id': reminderId,
    'scheduled_at': scheduledAt,
    'action': action,
    'at': DateTime.now().toIso8601String(),
  });
  ref.read(userRevisionProvider.notifier).bump();
  if (action == 'snoozed') await NotificationService.instance.sync(store);
}
