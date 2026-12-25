import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/domain/finance.dart';

/// Cómo va cada presupuesto en el mes seleccionado.
final monthBudgetStatusProvider = Provider<List<BudgetStatus>>((ref) {
  return computeBudgetStatus(
    ref.watch(budgetsProvider).value ?? const [],
    ref.watch(monthMovementsProvider),
    ref.watch(allCategoriesProvider).value ?? const {},
  );
});

/// Totales del presupuesto del mes seleccionado.
final budgetOverviewProvider = Provider<BudgetOverview>((ref) {
  return BudgetOverview(
    ref.watch(monthBudgetStatusProvider),
    ref.watch(selectedMonthProvider),
    ref.watch(clockProvider)(),
  );
});
