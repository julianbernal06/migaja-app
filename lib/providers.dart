import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/database.dart';
import 'data/repository.dart';
import 'review/month_review.dart';
import 'roast/roast_service.dart';

/// La base de datos del teléfono. Los tests la reemplazan por una en memoria.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<FinanceRepository>((ref) => FinanceRepository(ref.watch(databaseProvider)));

/// Cuentas activas (para elegir al registrar).
final accountsProvider = StreamProvider<List<Account>>(
  (ref) => ref.watch(repositoryProvider).watchAccounts(),
);

/// Todas las cuentas, incluidas archivadas (para mostrar nombres en el historial).
final allAccountsProvider = StreamProvider<Map<int, Account>>(
  (ref) => ref
      .watch(repositoryProvider)
      .watchAccounts(includeArchived: true)
      .map((list) => {for (final a in list) a.id: a}),
);

/// Categorías activas (para elegir al registrar).
final categoriesProvider = StreamProvider<List<ExpenseCategory>>(
  (ref) => ref.watch(repositoryProvider).watchCategories(),
);

/// Todas las categorías, incluidas archivadas.
final allCategoriesProvider = StreamProvider<Map<int, ExpenseCategory>>(
  (ref) => ref
      .watch(repositoryProvider)
      .watchCategories(includeArchived: true)
      .map((list) => {for (final c in list) c.id: c}),
);

final movementsProvider = StreamProvider<List<Movement>>(
  (ref) => ref.watch(repositoryProvider).watchMovements(),
);

/// Saldo actual de cada cuenta activa.
final balancesProvider = Provider<Map<int, int>>((ref) {
  final accounts = ref.watch(accountsProvider).value ?? const [];
  final movements = ref.watch(movementsProvider).value ?? const [];
  return computeBalances(accounts, movements);
});

/// Mes que se está viendo en el dashboard (siempre día 1).
class SelectedMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void previous() => state = DateTime(state.year, state.month - 1);
  void next() => state = DateTime(state.year, state.month + 1);
}

final selectedMonthProvider = NotifierProvider<SelectedMonthNotifier, DateTime>(SelectedMonthNotifier.new);

/// Movimientos del mes seleccionado.
final monthMovementsProvider = Provider<List<Movement>>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final movements = ref.watch(movementsProvider).value ?? const [];
  return movements.where((m) => m.date.year == month.year && m.date.month == month.month).toList();
});

// ---------------------------------------------------------------- Presupuestos

final budgetsProvider = StreamProvider<List<Budget>>((ref) => ref.watch(repositoryProvider).watchBudgets());

/// Cómo va cada presupuesto en el mes seleccionado.
final monthBudgetStatusProvider = Provider<List<BudgetStatus>>((ref) {
  return computeBudgetStatus(
    ref.watch(budgetsProvider).value ?? const [],
    ref.watch(monthMovementsProvider),
    ref.watch(allCategoriesProvider).value ?? const {},
  );
});

final budgetOverviewProvider = Provider<BudgetOverview>((ref) {
  return BudgetOverview(ref.watch(monthBudgetStatusProvider), ref.watch(selectedMonthProvider), DateTime.now());
});

// ------------------------------------------------------------ Cierre de mes

/// Análisis de un mes (día 1 del mes) contra los topes actuales.
final monthReviewProvider = Provider.family<MonthReview, DateTime>((ref, month) {
  final movements = (ref.watch(movementsProvider).value ?? const <Movement>[])
      .where((m) => m.date.year == month.year && m.date.month == month.month)
      .toList();
  return reviewMonth(
    month: month,
    movements: movements,
    budgets: ref.watch(budgetsProvider).value ?? const [],
    categories: ref.watch(allCategoriesProvider).value ?? const {},
  );
});

/// Clave de ajustes que marca un cierre como visto ('1') o descartado ('skip').
String reviewKey(DateTime month) => 'review.${month.year}-${month.month}';

// ------------------------------------------------------- Ajustes y comentarios

final settingsProvider = StreamProvider<Map<String, String>>((ref) => ref.watch(repositoryProvider).watchSettings());

final roastServiceProvider = Provider<RoastService>((ref) => RoastService(ref.watch(repositoryProvider)));
