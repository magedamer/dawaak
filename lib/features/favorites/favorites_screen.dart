import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/search/normalizer.dart';
import '../../core/widgets/widgets.dart';

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    ref.watch(userRevisionProvider);
    final all = ref.watch(medicinesProvider).byIds(ref.watch(userProvider).favoriteIds());
    final q = normalizeSearch(_query);
    final shown = all
        .where((m) => normalizeSearch('${m.nameAr ?? ''} ${m.nameEn} ${m.scientificName ?? ''}').contains(q))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('المفضلة')),
      body: all.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border,
              title: 'لا توجد أدوية مفضلة',
              message: 'اضغط على القلب في صفحة أي دواء لتجده هنا.',
              action: FilledButton(
                  onPressed: () => ref.read(tabProvider.notifier).go(1), child: const Text('تصفح الأدوية')),
            )
          : ListView(padding: const EdgeInsets.all(16), children: [
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(hintText: 'ابحث في المفضلة', prefixIcon: Icon(Icons.search)),
              ),
              const SizedBox(height: 14),
              for (final m in shown) MedicineCard(m),
              if (shown.isEmpty) const Center(child: Text('لا توجد نتائج')),
            ]),
    );
  }
}
