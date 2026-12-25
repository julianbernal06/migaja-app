/// Providers compartidos por toda la app: base de datos, repositorios, reloj
/// y los datos que casi todas las pantallas necesitan.
///
/// Los providers propios de una funcionalidad viven en su carpeta
/// (ej. `features/budget/budget_providers.dart`).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/core/clock.dart';
import 'package:gastos_hormiga/data/app_repositories.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';

/// La base de datos del teléfono. Los tests la reemplazan por una en memoria.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Hora actual. Los tests la reemplazan para fijar "hoy".
final clockProvider = Provider<Clock>((ref) => systemClock);

final reposProvider = Provider<AppRepositories>((ref) => AppRepositories(ref.watch(databaseProvider)));

// --------------------------------------------------------------- Cuentas

/// Cuentas activas (para elegir al registrar).
final accountsProvider = StreamProvider<List<Account>>((ref) => ref.watch(reposProvider).accounts.watch());

/// Todas las cuentas, incluidas archivadas (para mostrar nombres en el historial).
final allAccountsProvider = StreamProvider<Map<int, Account>>(
  (ref) => ref
      .watch(reposProvider)
      .accounts
      .watch(includeArchived: true)
      .map((list) => {for (final a in list) a.id: a}),
);

final _balancesStreamProvider = StreamProvider<Map<int, int>>((ref) => ref.watch(reposProvider).accounts.watchBalances());

/// Saldo actual de cada cuenta activa (calculado en SQL).
final balancesProvider = Provider<Map<int, int>>((ref) => ref.watch(_balancesStreamProvider).value ?? const {});

// ------------------------------------------------------------ Categorías

/// Categorías activas (para elegir al registrar).
final categoriesProvider = StreamProvider<List<ExpenseCategory>>((ref) => ref.watch(reposProvider).categories.watch());

/// Todas las categorías, incluidas archivadas.
final allCategoriesProvider = StreamProvider<Map<int, ExpenseCategory>>(
  (ref) => ref
      .watch(reposProvider)
      .categories
      .watch(includeArchived: true)
      .map((list) => {for (final c in list) c.id: c}),
);

// ----------------------------------------------------------- Movimientos

/// Movimientos de un mes (día 1 del mes), consultados por rango de fechas.
final movementsInMonthProvider = StreamProvider.family<List<Movement>, DateTime>(
  (ref, month) => ref.watch(reposProvider).movements.watchBetween(month, nextMonth(month)),
);

/// Mes que se está viendo en el dashboard (siempre día 1).
class SelectedMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => monthOf(ref.read(clockProvider)());

  void previous() => state = DateTime(state.year, state.month - 1);
  void next() => state = DateTime(state.year, state.month + 1);
}

final selectedMonthProvider = NotifierProvider<SelectedMonthNotifier, DateTime>(SelectedMonthNotifier.new);

/// Movimientos del mes seleccionado.
final monthMovementsProvider = Provider<List<Movement>>(
  (ref) => ref.watch(movementsInMonthProvider(ref.watch(selectedMonthProvider))).value ?? const [],
);

// ------------------------------------------------- Presupuestos y ajustes

final budgetsProvider = StreamProvider<List<Budget>>((ref) => ref.watch(reposProvider).budgets.watch());

/// Ajustes crudos (clave → valor). Cada funcionalidad los lee con su clase
/// de preferencias (RoastPrefs, ProfilePrefs, ReviewPrefs), nunca directo.
final settingsProvider = StreamProvider<Map<String, String>>((ref) => ref.watch(reposProvider).settings.watchAll());
