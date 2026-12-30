import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/form.dart';
import '../../core/widgets/widgets.dart';
import 'update_service.dart';

class UpdatesScreen extends ConsumerStatefulWidget {
  const UpdatesScreen({super.key});

  @override
  ConsumerState<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends ConsumerState<UpdatesScreen> {
  bool _busy = false;
  double? _progress;

  Future<void> _run(Future<String> Function(UpdateService) action, {bool reopen = false}) async {
    setState(() => _busy = true);
    var message = 'تعذر التحديث. تحقق من الإنترنت وحاول لاحقًا. بياناتك الحالية لم تتغير.';
    var done = false;
    try {
      message = await action(UpdateService(ref.read(appDataProvider)));
      done = true;
    } on FormatException catch (e) {
      message = 'رُفض ملف التحديث: ${e.message}';
    } catch (_) {}
    if (!mounted) return;
    showMessage(context, message);
    setState(() => _busy = false);
    ref.read(userRevisionProvider.notifier).bump();
    if (done && reopen) {
      // Leave this screen first: reopening closes the database handles.
      Navigator.of(context).popUntil((r) => r.isFirst);
      ref.invalidate(databasesProvider);
    }
  }

  void _report(double? value) {
    if (mounted) setState(() => _progress = value);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(userRevisionProvider);
    final service = UpdateService(ref.watch(appDataProvider));
    final catalog = ref.watch(medicinesProvider).dataInfo();
    final prices = ref.watch(pricesProvider).version();
    const notConfigured = 'لم يُحدد رابط التحديث في هذه النسخة';
    return Scaffold(
      appBar: AppBar(title: const Text('تحديث البيانات')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (_busy) LinearProgressIndicator(value: _progress),
        const SectionTitle('الأسعار'),
        Text(prices == null ? 'لم تُحمّل أسعار بعد.' : 'الإصدار ${prices['version']}، نُشر ${prices['published_at']}'),
        if (kPricesManifestUrl.isEmpty) const Text(notConfigured),
        FilledButton(
            onPressed: _busy || kPricesManifestUrl.isEmpty ? null : () => _run((s) => s.updatePrices(_report)),
            child: const Text('تحديث الأسعار')),
        const SectionTitle('دليل الأدوية'),
        Text('الإصدار ${catalog['version']}، ${catalog['record_count']} مستحضر'),
        if (kCatalogManifestUrl.isEmpty) const Text(notConfigured),
        FilledButton(
            onPressed: _busy || kCatalogManifestUrl.isEmpty
                ? null
                : () => _run((s) async => await s.updateCatalog(_report) ? 'تم تحديث الدليل' : 'الدليل محدث',
                    reopen: true),
            child: const Text('تحديث الدليل')),
        if (service.canRollback)
          TextButton(
            onPressed: _busy
                ? null
                : () => _run((s) async {
                      await s.rollback();
                      return 'تم الرجوع للنسخة السابقة';
                    }, reopen: true),
            child: const Text('الرجوع إلى النسخة السابقة'),
          ),
      ]),
    );
  }
}
