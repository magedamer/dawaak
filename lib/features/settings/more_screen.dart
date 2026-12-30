import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers.dart';
import '../../core/widgets/form.dart';
import '../../core/widgets/widgets.dart';
import '../backup/backup_screen.dart';
import '../data_updates/updates_screen.dart';
import '../reminders/notification_service.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeProvider);
    final info = ref.watch(medicinesProvider).dataInfo();

    void text(String title, String body) => showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: Text(body)),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسنًا'))],
          ),
        );

    void push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    Widget tile(IconData icon, String title, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(child: ListTile(leading: Icon(icon), title: Text(title), onTap: onTap)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const SectionTitle('المظهر'),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.light, label: Text('فاتح')),
            ButtonSegment(value: ThemeMode.dark, label: Text('داكن')),
            ButtonSegment(value: ThemeMode.system, label: Text('تلقائي')),
          ],
          selected: {mode},
          onSelectionChanged: (s) => ref.read(themeProvider.notifier).choose(s.first),
        ),
        const SectionTitle('البيانات والخصوصية'),
        tile(Icons.system_update_alt, 'تحديث الأسعار ودليل الأدوية', () => push(const UpdatesScreen())),
        tile(Icons.backup_outlined, 'النسخ الاحتياطي والاستعادة', () => push(const BackupScreen())),
        tile(Icons.notifications_outlined, 'السماح بإشعارات التذكير', () async {
          final ok = await NotificationService.instance.requestPermissions();
          if (context.mounted) {
            showMessage(context, ok ? 'الإشعارات مفعلة' : 'فعّل الإشعارات من إعدادات الهاتف');
          }
        }),
        tile(
            Icons.share_outlined,
            'مشاركة التطبيق',
            () => SharePlus.instance
                .share(ShareParams(text: 'دواك: دليل أدوية يعمل دون إنترنت، مع تذكير بمواعيد أدويتك.'))),
        tile(Icons.storage_outlined, 'معلومات قاعدة البيانات', () {
          text(
              'قاعدة البيانات',
              'الإصدار: ${info['version']}\nعدد المستحضرات: ${info['record_count']}\n'
                  'بُنيت في: ${info['published_at']}\nالمصدر: ${info['name']}\n${info['url']}\n'
                  'الرخصة: ${info['license']}\nهذا المصدر ليس تابعًا لهيئة الدواء المصرية.');
        }),
        tile(Icons.delete_sweep_outlined, 'مسح سجل البحث والمشاهدة', () {
          ref.read(userProvider).clearHistory();
          ref.read(userRevisionProvider.notifier).bump();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم المسح')));
        }),
        tile(
            Icons.privacy_tip_outlined,
            'سياسة الخصوصية',
            () => text('الخصوصية',
                'أدويتك وروشتاتك وصورها ومفضلتك محفوظة على هاتفك فقط، ولا نرسلها إلى أي خادم ولا نطلب حسابًا.\n\n'
                    'يعرض التطبيق إعلانات Google AdMob، وقد تجمع Google معرف الإعلانات وبيانات الجهاز. '
                    'لا نمرر إليها أدويتك أو بحثك.\n\nالكاميرا: للباركود وتصوير الروشتة فقط. الإشعارات: لمواعيد الدواء.')),
        tile(
            Icons.info_outline,
            'حول دواك',
            () => text('دواك 1.0.0',
                'دليل أدوية يعمل دون إنترنت.\nالمعلومات للاسترشاد ولا تغني عن استشارة الطبيب أو الصيدلي.')),
      ]),
    );
  }
}
