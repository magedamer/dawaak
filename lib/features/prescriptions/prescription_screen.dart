import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/db/store.dart';
import '../../core/providers.dart';
import '../../core/widgets/form.dart';
import '../../core/widgets/widgets.dart';
import '../medicines/medicine_picker.dart';
import 'images.dart';

class PrescriptionScreen extends ConsumerStatefulWidget {
  const PrescriptionScreen({super.key, this.id});
  final int? id;

  @override
  ConsumerState<PrescriptionScreen> createState() => _PrescriptionScreenState();
}

class _PrescriptionScreenState extends ConsumerState<PrescriptionScreen> {
  final _title = TextEditingController();
  final _doctor = TextEditingController();
  final _notes = TextEditingController();
  final _item = TextEditingController();
  final _items = <DbRow>[];
  String _date = isoDate(DateTime.now());
  String? _image;

  String get _dir => ref.read(appDataProvider).dir;

  @override
  void initState() {
    super.initState();
    if (widget.id == null) return;
    final store = ref.read(storeProvider);
    final r = store.query('SELECT * FROM prescriptions WHERE id = ?', [widget.id]).first;
    _title.text = r['title'] as String;
    _doctor.text = (r['doctor'] as String?) ?? '';
    _notes.text = (r['notes'] as String?) ?? '';
    _date = r['date'] as String;
    _image = r['image'] as String?;
    _items.addAll(
        store.query('SELECT medicine_id, name, note FROM prescription_items WHERE prescription_id = ?', [widget.id]));
  }

  @override
  void dispose() {
    for (final c in [_title, _doctor, _notes, _item]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
      if (picked == null) return;
      final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
      await imageFile(_dir, name).writeAsBytes(await picked.readAsBytes());
      setState(() => _image = name);
    } catch (e) {
      if (mounted) showMessage(context, 'تعذر الوصول للصورة أو الكاميرا');
    }
  }

  void _save() {
    if (_title.text.trim().isEmpty) {
      showMessage(context, 'اكتب عنوان الروشتة');
      return;
    }
    final store = ref.read(storeProvider);
    store.transaction(() {
      final id = store.save('prescriptions', widget.id, {
        'title': _title.text.trim(),
        'doctor': _doctor.text.trim(),
        'date': _date,
        'notes': _notes.text.trim(),
        'image': _image,
      });
      store.db.execute('DELETE FROM prescription_items WHERE prescription_id = ?', [id]);
      for (final item in _items) {
        store.insert('prescription_items', {...item, 'prescription_id': id});
      }
    });
    ref.read(userRevisionProvider.notifier).bump();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الروشتة'), actions: [
          if (widget.id != null)
            IconButton(
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirm(context, 'حذف الروشتة؟')) return;
                ref.read(storeProvider).delete('prescriptions', widget.id!);
                if (_image != null) {
                  final file = imageFile(_dir, _image!);
                  if (file.existsSync()) file.deleteSync();
                }
                ref.read(userRevisionProvider.notifier).bump();
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          field(_title, 'عنوان الروشتة'),
          field(_doctor, 'اسم الطبيب (اختياري)'),
          DateField(label: 'التاريخ', value: _date, onChanged: (v) => setState(() => _date = v!)),
          field(_notes, 'ملاحظات', lines: 3),
          const SectionTitle('الأدوية'),
          for (var i = 0; i < _items.length; i++)
            ListTile(
              title: Text('${_items[i]['name']}'),
              trailing: IconButton(
                  tooltip: 'إزالة', icon: const Icon(Icons.close), onPressed: () => setState(() => _items.removeAt(i))),
            ),
          field(_item, 'اكتب اسم دواء'),
          Wrap(spacing: 8, children: [
            OutlinedButton(
              onPressed: () {
                if (_item.text.trim().isEmpty) return;
                setState(() => _items.add({'medicine_id': null, 'name': _item.text.trim(), 'note': null}));
                _item.clear();
              },
              child: const Text('إضافة المكتوب'),
            ),
            OutlinedButton(
              onPressed: () async {
                final m = await pickMedicine(context);
                if (m != null) setState(() => _items.add({'medicine_id': m.id, 'name': m.title, 'note': null}));
              },
              child: const Text('من الدليل'),
            ),
          ]),
          const SectionTitle('صورة الروشتة'),
          if (_image != null && imageFile(_dir, _image!).existsSync())
            InteractiveViewer(child: Image.file(imageFile(_dir, _image!))),
          Wrap(spacing: 8, children: [
            TextButton.icon(
                onPressed: () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('الكاميرا')),
            TextButton.icon(
                onPressed: () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.image_outlined),
                label: const Text('المعرض')),
          ]),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('حفظ')),
        ]),
      );
}
