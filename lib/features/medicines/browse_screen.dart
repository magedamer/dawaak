import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/widgets.dart';
import '../barcode/scan_screen.dart';
import 'medicine.dart';

class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  late final _text = TextEditingController(text: ref.read(filterProvider).query);
  Timer? _debounce;
  int _limit = MedicineRepository.pageSize;

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _update(SearchFilter f) {
    setState(() => _limit = MedicineRepository.pageSize);
    ref.read(filterProvider.notifier).apply(f);
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180),
        () => _update(ref.read(filterProvider).copyWith(query: value)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(filterProvider, (_, next) {
      // Keep the box in step when Home sets the filter, without fighting typing.
      if (next.query != _text.text && !(_debounce?.isActive ?? false)) _text.text = next.query;
    });
    ref.watch(userRevisionProvider);
    final filter = ref.watch(filterProvider);
    final repo = ref.watch(medicinesProvider);
    final digits = filter.query.trim();
    final barcodeId = kBarcodePattern.hasMatch(digits) ? repo.idByBarcode(digits) : null;
    final result = barcodeId != null
        ? SearchResult(repo.byIds([barcodeId]))
        : repo.search(filter, limit: _limit);
    final history = filter.query.isEmpty ? ref.watch(userProvider).searches() : const <String>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأدوية'),
        actions: [
          IconButton(
            tooltip: 'مسح الباركود',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScanScreen())),
          ),
          IconButton(
            tooltip: filter.sortByName ? 'ترتيب حسب الصلة' : 'ترتيب أبجدي',
            isSelected: filter.sortByName,
            icon: const Icon(Icons.sort_by_alpha),
            onPressed: () => _update(filter.copyWith(sortByName: !filter.sortByName)),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _text,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
              ref.read(userProvider).addSearch(value);
              ref.read(userRevisionProvider.notifier).bump();
            },
            decoration: InputDecoration(
              hintText: 'اسم تجاري، مادة فعالة (بالإنجليزية)، شركة',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: filter.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _debounce?.cancel();
                        _text.clear();
                        _update(filter.copyWith(query: ''));
                      }),
            ),
          ),
        ),
        _Chips(
          labels: kKindLabels,
          selected: filter.kind,
          onSelected: (k) => _update(filter.copyWith(kind: () => k)),
        ),
        _Chips(
          labels: kFormLabels,
          selected: filter.form,
          onSelected: (v) => _update(filter.copyWith(form: () => v)),
        ),
        if (history.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              for (final q in history)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ActionChip(
                      avatar: const Icon(Icons.history, size: 16),
                      label: Text(q),
                      onPressed: () => _update(filter.copyWith(query: q))),
                ),
            ]),
          ),
        if (result.approximate)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('لا يوجد تطابق تام. هذه نتائج قريبة، تأكد من الاسم.'),
          ),
        Expanded(
          child: result.items.isEmpty
              ? const EmptyState(
                  icon: Icons.search_off,
                  title: 'لا توجد نتائج',
                  message: 'جرّب كتابة الاسم بالإنجليزية أو أزل عوامل التصفية.')
              : ListView.builder(
                  key: ValueKey('${filter.query}/${filter.kind}/${filter.form}/${filter.sortByName}'),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(16),
                  itemCount: result.items.length + (result.hasMore ? 1 : 0),
                  itemBuilder: (context, i) => i < result.items.length
                      ? MedicineCard(result.items[i])
                      : TextButton(
                          onPressed: () => setState(() => _limit += MedicineRepository.pageSize),
                          child: const Text('عرض المزيد')),
                ),
        ),
      ]),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.labels, required this.selected, required this.onSelected});
  final Map<String, String> labels;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          for (final e in labels.entries)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilterChip(
                label: Text(e.value),
                selected: selected == e.key,
                onSelected: (on) => onSelected(on ? e.key : null),
              ),
            ),
        ]),
      );
}
