import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers.dart';
import '../../core/widgets/form.dart';
import '../reminders/notification_service.dart';
import 'backup.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_password.text.length < 8) {
      showMessage(context, 'كلمة المرور 8 أحرف على الأقل');
      return;
    }
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) showMessage(context, failure);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _export() async {
    final bytes = await createBackup(ref.read(storeProvider), ref.read(appDataProvider).dir, _password.text);
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'application/octet-stream')],
      fileNameOverrides: ['dawaak-${isoDate(DateTime.now())}.dwk'],
    ));
  }

  Future<void> _import() async {
    final file = await openFile();
    if (file == null || !mounted) return;
    if (!await confirm(context, 'ستحل النسخة محل بياناتك الحالية. متابعة؟')) return;
    final store = ref.read(storeProvider);
    await restoreBackup(store, ref.read(appDataProvider).dir, _password.text, await file.readAsBytes());
    ref.read(userRevisionProvider.notifier).bump();
    ref.invalidate(themeProvider);
    await NotificationService.instance.sync(store);
    if (mounted) showMessage(context, 'تمت الاستعادة');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('النسخ الاحتياطي')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('النسخة مشفرة بكلمة مرورك وتحفظ في المكان الذي تختاره. '
              'إن نسيت كلمة المرور فلا يمكن استعادتها.'),
          const SizedBox(height: 12),
          TextField(
              controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور')),
          const SizedBox(height: 16),
          if (_busy) const LinearProgressIndicator(),
          FilledButton(
              onPressed: _busy ? null : () => _run(_export, 'تعذر إنشاء النسخة'), child: const Text('إنشاء نسخة')),
          OutlinedButton(
              onPressed: _busy ? null : () => _run(_import, 'كلمة المرور خاطئة أو الملف تالف'),
              child: const Text('استعادة من ملف')),
        ]),
      );
}
