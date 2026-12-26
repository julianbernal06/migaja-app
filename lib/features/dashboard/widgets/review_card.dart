import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/features/review/review_prefs.dart';
import 'package:gastos_hormiga/features/review/review_providers.dart';
import 'package:gastos_hormiga/shared/theme.dart';

/// Invita a ver el cierre del mes anterior, si tuvo gastos, hay topes y
/// todavía no se ha visto ni descartado.
class ReviewCard extends ConsumerWidget {
  const ReviewCard({super.key, required this.onOpen});
  final ValueChanged<DateTime> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoy = monthOf(ref.watch(clockProvider)());
    final anterior = DateTime(hoy.year, hoy.month - 1);
    final hayTopes = (ref.watch(budgetsProvider).value ?? const []).isNotEmpty;
    if (!hayTopes || ref.watch(reviewStateProvider(anterior)) != ReviewState.pending) {
      return const SizedBox.shrink();
    }
    if (ref.watch(monthReviewProvider(anterior)).summary.gastado == 0) return const SizedBox.shrink();

    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        color: c.tertiaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 16, right: 4, top: 4, bottom: 4),
          leading: const Text('📊', style: TextStyle(fontSize: 26)),
          title: Text('¿Cómo te fue en ${monthName(anterior)}?',
              style: context.text.titleSmall?.copyWith(color: c.onTertiaryContainer)),
          subtitle: Text('Mira tu cierre y ajusta los topes',
              style: context.text.bodySmall?.copyWith(color: c.onTertiaryContainer.withValues(alpha: 0.8))),
          onTap: () => onOpen(anterior),
          trailing: IconButton(
            icon: Icon(Icons.close_rounded, color: c.onTertiaryContainer),
            tooltip: 'Descartar',
            onPressed: () => ReviewPrefs.skip(ref.read(reposProvider).settings, anterior),
          ),
        ),
      ),
    );
  }
}
