import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'medicine.dart';

Future<Medicine?> pickMedicine(BuildContext context) =>
    Navigator.of(context).push<Medicine>(MaterialPageRoute(builder: (_) => const _Picker()));

class _Picker extends ConsumerStatefulWidget {
  const _Picker();

  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final items = _query.trim().isEmpty
        ? const <Medicine>[]
        : ref.watch(medicinesProvider).search(SearchFilter(query: _query)).items;
    return Scaffold(
      appBar: AppBar(title: const Text('اختر من الدليل')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            autofocus: true,
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(hintText: 'اسم الدواء', prefixIcon: Icon(Icons.search)),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) => ListTile(
              title: Text(items[i].title),
              subtitle: Text(items[i].nameEn, textDirection: TextDirection.ltr, textAlign: TextAlign.right),
              onTap: () => Navigator.pop(context, items[i]),
            ),
          ),
        ),
      ]),
    );
  }
}
