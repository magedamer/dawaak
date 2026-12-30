import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../medicines/details_screen.dart';
import '../medicines/medicine_picker.dart';

final kBarcodePattern = RegExp(r'^[0-9]{8,14}$');

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final _camera = MobileScannerController();
  final _manual = TextEditingController();
  String? _code;

  @override
  void dispose() {
    _camera.dispose();
    _manual.dispose();
    super.dispose();
  }

  void _found(String code) {
    if (code != _code && kBarcodePattern.hasMatch(code)) setState(() => _code = code);
  }

  Widget _result(String code) {
    final repo = ref.watch(medicinesProvider);
    final store = ref.watch(storeProvider);
    var id = repo.idByBarcode(code);
    final personal = id == null;
    id ??= store.query('SELECT medicine_id FROM user_barcodes WHERE barcode = ?', [code]).firstOrNull?['medicine_id']
        as String?;
    final medicine = id == null ? null : repo.byIds([id]).firstOrNull;
    if (medicine != null) {
      return Card(
        child: ListTile(
          title: Text(medicine.title),
          subtitle: Text(personal ? '$code · ربط أضفته أنت' : code),
          trailing: personal
              ? IconButton(
                  tooltip: 'إلغاء الربط',
                  icon: const Icon(Icons.link_off),
                  onPressed: () => setState(() => store.db.execute('DELETE FROM user_barcodes WHERE barcode = ?', [code])))
              : const Icon(Icons.chevron_right),
          onTap: () => openMedicine(context, ref, medicine.id),
        ),
      );
    }
    return Card(
      child: ListTile(
        title: const Text('هذا الباركود غير موجود في الدليل'),
        subtitle: Text('$code\nيمكنك ربطه بدواء على هاتفك فقط. تأكد من مطابقة العبوة.'),
        isThreeLine: true,
        trailing: TextButton(
          child: const Text('ربط'),
          onPressed: () async {
            final m = await pickMedicine(context);
            if (m == null || !mounted) return;
            setState(() => store.db.execute('INSERT OR REPLACE INTO user_barcodes VALUES(?, ?)', [code, m.id]));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('مسح الباركود'), actions: [
          IconButton(tooltip: 'الفلاش', icon: const Icon(Icons.flashlight_on_outlined), onPressed: _camera.toggleTorch),
        ]),
        body: Column(children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              MobileScanner(
                controller: _camera,
                onDetect: (capture) {
                  final value = capture.barcodes.firstOrNull?.rawValue;
                  if (value != null) _found(value);
                },
                errorBuilder: (context, error) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                        'تعذر فتح الكاميرا. تُستخدم فقط لقراءة الباركود. اسمح بها من إعدادات التطبيق أو أدخل الرقم يدويًا.',
                        textAlign: TextAlign.center),
                  ),
                ),
              ),
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: 280,
                    height: 160,
                    decoration: BoxDecoration(
                        border: Border.all(color: AppColors.mint, width: 3), borderRadius: BorderRadius.circular(20)),
                  ),
                ),
              ),
            ]),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                if (_code != null) _result(_code!),
                const SizedBox(height: 8),
                TextField(
                  controller: _manual,
                  keyboardType: TextInputType.number,
                  onSubmitted: (v) => _found(v.trim()),
                  decoration: InputDecoration(
                    hintText: 'أو أدخل رقم الباركود',
                    suffixIcon: IconButton(
                        tooltip: 'بحث', icon: const Icon(Icons.search), onPressed: () => _found(_manual.text.trim())),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      );
}
