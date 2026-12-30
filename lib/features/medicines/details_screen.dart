import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../ads/ads.dart';
import '../my_medications/medication_screen.dart';
import 'medicine.dart';

void openMedicine(BuildContext context, WidgetRef ref, String id) {
  final user = ref.read(userProvider);
  user.markViewed(id);
  if (ref.read(tabProvider) == 1) user.addSearch(ref.read(filterProvider).query);
  ref.read(userRevisionProvider.notifier).bump();
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => DetailsScreen(id: id)))
      .then((_) => Ads.afterDetails());
}

class DetailsScreen extends ConsumerWidget {
  const DetailsScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(userRevisionProvider);
    final repo = ref.watch(medicinesProvider);
    final r = repo.details(id);
    if (r == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
            icon: Icons.help_outline, title: 'المستحضر غير موجود', message: 'ربما حُذف في تحديث قاعدة البيانات.'),
      );
    }
    final favorite = ref.watch(userProvider).isFavorite(id);
    final same = repo.sameIngredient(id);
    final barcodes = repo.barcodes(id);
    String? v(String column) => r[column]?.toString();
    final price = ref.watch(pricesProvider).current(id);
    // A price nobody re-checked for six months is flagged as possibly outdated.
    final stale = price != null &&
        DateTime.now().difference(DateTime.parse(price['verified_at'] as String)).inDays > 180;
    final nameEn = v('name_en')!;
    final title = v('name_ar') ?? nameEn;

    void snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

    return Scaffold(
      appBar: AppBar(actions: [
        IconButton(
          tooltip: favorite ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
          icon: Icon(favorite ? Icons.favorite : Icons.favorite_border, color: favorite ? Colors.redAccent : null),
          onPressed: () {
            ref.read(userProvider).toggleFavorite(id);
            ref.read(userRevisionProvider.notifier).bump();
          },
        ),
        IconButton(
          tooltip: 'نسخ الاسم',
          icon: const Icon(Icons.copy_outlined),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: nameEn));
            if (context.mounted) snack('تم نسخ الاسم');
          },
        ),
        IconButton(
          tooltip: 'مشاركة',
          icon: const Icon(Icons.share_outlined),
          onPressed: () => SharePlus.instance.share(ShareParams(
              text: '$title\n$nameEn\n${v('scientific_name') ?? ''}\n\nمن تطبيق دواك. راجع الطبيب أو الصيدلي.')),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        Text(nameEn, textDirection: TextDirection.ltr, textAlign: TextAlign.right),
        const SizedBox(height: 14),
        _Notice(
          icon: Icons.info_outline,
          text: r['source_official'] == 1
              ? 'المصدر رسمي.'
              : 'بيانات غير موثقة من جهة رسمية. الاسم العربي تقريبي (كتابة صوتية).',
        ),
        const SectionTitle('السعر'),
        _PriceCard(
          price: price == null ? null : '${price['price']} ${price['currency']}',
          details: price == null
              ? const []
              : [
                  ('سارٍ من', '${price['effective_from']}'),
                  ('تاريخ التحقق', '${price['verified_at']}'),
                  ('المصدر', '${price['source']}'),
                  ('رابط المصدر', '${price['source_url']}'),
                ],
        ),
        if (stale) const _Notice(icon: Icons.history, text: 'مر أكثر من 6 أشهر على التحقق من هذا السعر وقد يكون تغير.'),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.add),
          label: const Text('إضافة إلى أدويتي'),
          onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => MedicationScreen(medicineId: id, initialName: title))),
        ),
        const SectionTitle('بيانات المستحضر'),
        _Fields([
          ('المادة الفعالة', v('scientific_name')),
          ('التركيز', v('concentration') == null ? null : '${v('concentration')} ${v('concentration_unit') ?? ''}'),
          ('طريقة الاستخدام', r['form'] == null ? null : kFormLabels[v('form')] ?? v('form')),
          ('حجم العبوة', v('pack_size')),
          ('التصنيف الدوائي', v('category')),
          ('النوع (تقديري)', kKindLabels[v('kind')]),
          ('الشركة', v('manufacturer')),
          ('بلد التصنيع', v('country')),
          ('صاحب التسجيل', v('registrant')),
          ('حالة التسجيل', v('registration_status')),
          ('رقم التسجيل', v('registration_number')),
          ('الباركود', barcodes.isEmpty ? null : barcodes.join('\n')),
        ]),
        const SectionTitle('مصدر المعلومات'),
        _Fields([
          ('المصدر', v('source_name')),
          ('الرابط', v('source_url')),
          ('تاريخ البيانات', v('source_date')),
          ('تاريخ التحقق', v('verified_at')),
        ]),
        const SizedBox(height: 18),
        const _Notice(
          icon: Icons.health_and_safety_outlined,
          text: 'دواك لا يغني عن استشارة الطبيب أو الصيدلي. لا تغيّر دواءك دون الرجوع إليهما.',
        ),
        if (same.isNotEmpty) ...[
          const SectionTitle('مستحضرات بنفس المادة الفعالة'),
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('قد تختلف في التركيز أو الشكل، وليست بدائل موصى بها.', style: TextStyle(fontSize: 12)),
          ),
          for (final m in same) MedicineCard(m),
        ],
      ]),
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.price, required this.details});
  final String? price;
  final List<(String, String)> details;

  @override
  Widget build(BuildContext context) {
    if (price == null) {
      return const _Notice(icon: Icons.sell_outlined, text: 'السعر غير متوفر أو لم يتم التحقق منه');
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('آخر سعر موثق'),
          Text(price!, style: Theme.of(context).textTheme.headlineMedium),
          for (final (label, value) in details) Text('$label: $value', style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }
}

class _Fields extends StatelessWidget {
  const _Fields(this.fields);
  final List<(String, String?)> fields;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(children: [
          for (final (label, value) in fields)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 115, child: Text(label, style: muted)),
                Expanded(child: SelectableText(value ?? 'غير متوفر', style: value == null ? muted : null)),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: AppColors.amber.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(icon, color: AppColors.amber),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}
