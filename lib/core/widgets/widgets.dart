import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/medicines/details_screen.dart';
import '../../features/medicines/medicine.dart';
import '../theme/app_theme.dart';

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action});

  final IconData icon;
  final String title, message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(radius: 44, backgroundColor: scheme.secondaryContainer, child: Icon(icon, size: 42)),
          const SizedBox(height: 18),
          Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ]),
      ),
    );
  }
}

class MedicineCard extends ConsumerWidget {
  const MedicineCard(this.medicine, {super.key});
  final Medicine medicine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openMedicine(context, ref, medicine.id),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    color: AppColors.teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Icon(formIcon(medicine.form), color: scheme.secondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(medicine.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(medicine.nameEn,
                      maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: muted),
                  if (medicine.scientificName != null)
                    Text(medicine.scientificName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: muted.copyWith(color: scheme.secondary)),
                ]),
              ),
              const Icon(Icons.chevron_right),
            ]),
          ),
        ),
      ),
    );
  }
}

IconData formIcon(String? form) => switch (form) {
      'ORAL.SOLID' => Icons.medication_outlined,
      'ORAL.LIQUID' => Icons.medication_liquid_outlined,
      'INJECTION' => Icons.vaccines_outlined,
      'EYE' => Icons.visibility_outlined,
      'EAR' => Icons.hearing_outlined,
      'EFF' => Icons.bubble_chart_outlined,
      'TOPICAL' || 'SOAP' => Icons.spa_outlined,
      'SPRAY' => Icons.air_outlined,
      _ => Icons.local_pharmacy_outlined,
    };
