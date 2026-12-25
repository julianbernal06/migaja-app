import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/features/review/review_prefs.dart';
import 'package:gastos_hormiga/features/review/review_providers.dart';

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

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      color: Colors.amber.shade50,
      child: ListTile(
        leading: const Text('📊', style: TextStyle(fontSize: 26)),
        title: Text('¿Cómo te fue en ${monthName(anterior)}?'),
        subtitle: const Text('Mira tu cierre y ajusta los topes'),
        onTap: () => onOpen(anterior),
        trailing: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Descartar',
          onPressed: () => ReviewPrefs.skip(ref.read(reposProvider).settings, anterior),
        ),
      ),
    );
  }
}
