import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../core/widgets/form.dart';
import '../ads/ads.dart';
import '../barcode/scan_screen.dart';
import '../medicines/medicine.dart';
import '../reminders/reminder_actions.dart';
import '../reminders/schedule.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(userRevisionProvider);
    final repo = ref.watch(medicinesProvider);
    final user = ref.watch(userProvider);
    final info = repo.dataInfo();
    final recent = repo.byIds(user.recentIds()).take(4).toList();
    final favorites = repo.byIds(user.favoriteIds()).take(3).toList();

    final mostViewed = repo.byIds(user.mostViewedIds());
    final store = ref.watch(storeProvider);
    final activeCount =
        store.query("SELECT count(*) AS n FROM user_medications WHERE status = 'active'").first['n'] as int;
    final now = DateTime.now();
    final upcoming = [
      for (final r in store.query('''SELECT r.*, m.name, m.start_date, m.end_date FROM medication_reminders r
          JOIN user_medications m ON m.id = r.medication_id WHERE r.enabled = 1 AND m.status = 'active' '''))
        for (final at in Reminder.fromRecord(r).next(now, limit: 2)) (at, '${r['name']}', r['id'] as int),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    void browse(SearchFilter f) {
      ref.read(filterProvider.notifier).apply(f);
      ref.read(tabProvider.notifier).go(1);
    }

    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          Image.asset('assets/icons/logo.png', width: 48, height: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('دواك', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const Text('أهلًا بك، ابحث عن دوائك'),
            ]),
          ),
          IconButton(
              tooltip: 'التذكيرات',
              icon: const Icon(Icons.notifications_outlined),
              onPressed: () => ref.read(tabProvider.notifier).go(2)),
          IconButton(
              tooltip: 'المزيد',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => ref.read(tabProvider.notifier).go(4)),
        ]),
        const SizedBox(height: 18),
        Material(
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.blue, AppColors.teal])),
            child: InkWell(
              onTap: () => browse(const SearchFilter()),
              child: const Padding(
                padding: EdgeInsets.all(22),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ابحث في دليل الأدوية',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                  SizedBox(height: 14),
                  Row(children: [
                    Icon(Icons.search, color: AppColors.mint),
                    SizedBox(width: 8),
                    Expanded(child: Text('الاسم أو المادة الفعالة…', style: TextStyle(color: Colors.white70))),
                  ]),
                ]),
              ),
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScanScreen())),
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('مسح الباركود'),
        ),
        const SectionTitle('أدويتي'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.medication_outlined),
            title: Text(activeCount == 0 ? 'لم تضف أدوية بعد' : 'أدوية حالية: $activeCount'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => ref.read(tabProvider.notifier).go(2),
          ),
        ),
        if (upcoming.isNotEmpty) ...[
          const SectionTitle('التذكيرات القادمة'),
          for (final (at, name, reminderId) in upcoming.take(3))
            Card(
              child: ListTile(
                leading: const Icon(Icons.alarm),
                title: Text(name),
                subtitle: Text('${isoDate(at)}  ${TimeOfDay.fromDateTime(at).format(context)}'),
                onTap: () => showDoseActions(context, ref, reminderId, at.toIso8601String()),
              ),
            ),
        ],
        const SectionTitle('التصنيفات'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in kKindLabels.entries)
            ActionChip(label: Text(e.value), onPressed: () => browse(SearchFilter(kind: e.key))),
        ]),
        if (mostViewed.length >= 3) ...[
          const SectionTitle('الأكثر مشاهدة عندك'),
          for (final m in mostViewed) MedicineCard(m),
        ],
        if (recent.isNotEmpty) ...[
          const SectionTitle('شاهدتها مؤخرًا'),
          for (final m in recent) MedicineCard(m),
        ],
        if (favorites.isNotEmpty) ...[
          const SectionTitle('المفضلة'),
          for (final m in favorites) MedicineCard(m),
        ],
        const SectionTitle('قاعدة البيانات'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.storage_outlined),
            title: Text('${info['record_count']} مستحضر، تعمل دون إنترنت'),
            subtitle: Text('تاريخ البيانات: ${info['data_date']} (مصدر غير رسمي)'),
          ),
        ),
        const BannerSlot(),
      ]),
    );
  }
}
