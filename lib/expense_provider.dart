import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'expense.dart';

final isarProvider = Provider<Isar>((ref) => throw UnimplementedError());

// ---------------------------------------------------------------------------
// Lectura: streams que se actualizan solos cuando cambia la base de datos.
// ---------------------------------------------------------------------------

/// Cuentas activas (no archivadas).
final accountsProvider = StreamProvider<List<Account>>((ref) {
  final isar = ref.watch(isarProvider);
  return isar.accounts.filter().archivedEqualTo(false).watch(fireImmediately: true);
});

/// Todos los gastos, del más reciente al más antiguo.
final expensesProvider = StreamProvider<List<Expense>>((ref) {
  final isar = ref.watch(isarProvider);
  // Isar 3 no permite ordenar por id; la fecha incluye hora, basta con ella.
  return isar.expenses.where().sortByDateDesc().watch(fireImmediately: true);
});

/// Todos los ingresos.
final incomesProvider = StreamProvider<List<Income>>((ref) {
  final isar = ref.watch(isarProvider);
  return isar.incomes.where().watch(fireImmediately: true);
});

/// Saldo actual de cada cuenta activa: accountId -> pesos.
final balancesProvider = Provider<Map<int, int>>((ref) {
  final accounts = ref.watch(accountsProvider).value ?? const [];
  final expenses = ref.watch(expensesProvider).value ?? const [];
  final incomes = ref.watch(incomesProvider).value ?? const [];
  return computeBalances(accounts, expenses, incomes);
});

/// Calcula el saldo de cada cuenta desde el historial.
/// Función pura para poder probarla sin base de datos.
Map<int, int> computeBalances(List<Account> accounts, List<Expense> expenses, List<Income> incomes) {
  final balances = {for (final a in accounts) a.id: a.initialBalance};
  for (final i in incomes) {
    if (balances.containsKey(i.accountId)) balances[i.accountId] = balances[i.accountId]! + i.amount;
  }
  for (final e in expenses) {
    if (balances.containsKey(e.accountId)) balances[e.accountId] = balances[e.accountId]! - e.amount;
  }
  return balances;
}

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

/// Gastos del mes seleccionado.
final monthExpensesProvider = Provider<List<Expense>>((ref) {
  final month = ref.watch(selectedMonthProvider);
  final expenses = ref.watch(expensesProvider).value ?? const [];
  return expenses.where((e) => e.date.year == month.year && e.date.month == month.month).toList();
});

// ---------------------------------------------------------------------------
// Escritura
// ---------------------------------------------------------------------------

final repositoryProvider = Provider<FinanceRepository>((ref) => FinanceRepository(ref.watch(isarProvider)));

class FinanceRepository {
  FinanceRepository(this._isar);
  final Isar _isar;

  Future<void> addAccount(String name, int initialBalance) async {
    final account = Account()
      ..name = name
      ..initialBalance = initialBalance;
    await _isar.writeTxn(() => _isar.accounts.put(account));
  }

  /// Registra una entrada de dinero (queda en el historial).
  Future<void> addIncome(int accountId, int amount, {String note = ''}) async {
    final income = Income()
      ..accountId = accountId
      ..amount = amount
      ..date = DateTime.now()
      ..note = note;
    await _isar.writeTxn(() => _isar.incomes.put(income));
  }

  /// Si la cuenta no tiene movimientos se borra; si tiene, se archiva
  /// para no perder el historial de gastos.
  Future<void> removeAccount(int accountId) async {
    await _isar.writeTxn(() async {
      final hasExpenses = await _isar.expenses.filter().accountIdEqualTo(accountId).isNotEmpty();
      final hasIncomes = await _isar.incomes.filter().accountIdEqualTo(accountId).isNotEmpty();
      if (!hasExpenses && !hasIncomes) {
        await _isar.accounts.delete(accountId);
        return;
      }
      final account = await _isar.accounts.get(accountId);
      if (account != null) {
        account.archived = true;
        await _isar.accounts.put(account);
      }
    });
  }

  Future<void> addExpense(String title, int amount, String category, int accountId, ExpenseType type) async {
    final expense = Expense()
      ..title = title
      ..amount = amount
      ..date = DateTime.now()
      ..category = category
      ..accountId = accountId
      ..type = type;
    await _isar.writeTxn(() => _isar.expenses.put(expense));
  }

  /// Borra un gasto. Como el saldo se calcula, el dinero "vuelve" solo a la
  /// cuenta original. Devuelve el gasto borrado para poder deshacer.
  Future<Expense?> deleteExpense(int expenseId) async {
    return _isar.writeTxn(() async {
      final expense = await _isar.expenses.get(expenseId);
      if (expense != null) await _isar.expenses.delete(expenseId);
      return expense;
    });
  }

  /// Vuelve a guardar un gasto borrado (deshacer), con su id y fecha originales.
  Future<void> restoreExpense(Expense expense) async {
    await _isar.writeTxn(() => _isar.expenses.put(expense));
  }
}
