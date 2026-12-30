import 'package:flutter/material.dart';

String isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class DateField extends StatelessWidget {
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.optional = false});
  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool optional;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        subtitle: Text(value ?? 'غير محدد'),
        leading: const Icon(Icons.event_outlined),
        trailing: optional && value != null
            ? IconButton(tooltip: 'إلغاء التاريخ', icon: const Icon(Icons.close), onPressed: () => onChanged(null))
            : null,
        onTap: () async {
          final picked = await showDatePicker(
              context: context,
              initialDate: value == null ? DateTime.now() : DateTime.parse(value!),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100));
          if (picked != null) onChanged(isoDate(picked));
        },
      );
}

Widget field(TextEditingController c, String label, {int lines = 1, TextInputType? keyboard}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
          controller: c, maxLines: lines, keyboardType: keyboard, decoration: InputDecoration(labelText: label)),
    );

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<bool> confirm(BuildContext context, String question) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأكيد')),
        ],
      ),
    ) ??
    false;
