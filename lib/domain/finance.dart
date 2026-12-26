/// Cálculos de dinero puros: no tocan la base de datos ni Flutter, así que
/// se pueden probar y reutilizar fácil.
library;

import 'package:gastos_hormiga/data/database.dart';

/// Saldo actual de cada cuenta: accountId -> pesos.
///
/// La app calcula los saldos en SQL (`AccountsRepository.watchBalances`);
/// esta versión es la referencia con la que se prueba esa consulta.
Map<int, int> computeBalances(List<Account> accounts, List<Movement> movements) {
  final balances = {for (final a in accounts) a.id: a.initialBalance};
  void add(int? accountId, int delta) {
    if (accountId != null && balances.containsKey(accountId)) {
      balances[accountId] = balances[accountId]! + delta;
    }
  }

  for (final m in movements) {
    switch (m.kind) {
      case MovementKind.expense:
        add(m.accountId, -m.amount);
      case MovementKind.income:
        add(m.accountId, m.amount);
      case MovementKind.transfer:
        add(m.accountId, -m.amount);
        add(m.toAccountId, m.amount);
    }
  }
  return balances;
}

/// Cómo va un presupuesto en un mes.
class BudgetStatus {
  const BudgetStatus({required this.budget, required this.spent, this.category});
  final Budget budget;
  final ExpenseCategory? category; // null si el tope es por tipo de gasto
  final int spent;

  int get limit => budget.amount;
  int get remaining => limit - spent;
  double get ratio => limit == 0 ? 0 : spent / limit;
  bool get isTypeBudget => budget.expenseType != null;

  /// Gasto fijo (arriendo, cuotas...): lo decide la categoría.
  bool get isFixed => category?.fixed ?? false;
}

/// ¿Este gasto cuenta para este presupuesto?
bool budgetApplies(Budget b, Movement m) =>
    m.kind == MovementKind.expense &&
    (b.categoryId != null ? m.categoryId == b.categoryId : m.expenseType == b.expenseType);

/// Cuánto se ha gastado de cada presupuesto con los movimientos dados
/// (normalmente los del mes). Primero los topes por tipo, luego los más apretados.
List<BudgetStatus> computeBudgetStatus(
  List<Budget> budgets,
  Iterable<Movement> movements,
  Map<int, ExpenseCategory> categories,
) {
  final result = [
    for (final b in budgets)
      BudgetStatus(
        budget: b,
        category: b.categoryId == null ? null : categories[b.categoryId],
        spent: movements.where((m) => budgetApplies(b, m)).fold(0, (s, m) => s + m.amount),
      ),
  ];
  result.sort((a, b) {
    if (a.isTypeBudget != b.isTypeBudget) return a.isTypeBudget ? -1 : 1;
    return b.ratio.compareTo(a.ratio);
  });
  return result;
}

/// Resumen global de los presupuestos por categoría del mes.
///
/// Separa los topes **flexibles** (comida, salidas...: lo que decides en el
/// día a día) de los **fijos** (aporte, cuotas...: se pagan sí o sí). El
/// "cuánto puedes gastar al día" sale solo de los flexibles.
/// (Los topes por tipo se solapan con las categorías, así que no se suman.)
class BudgetOverview {
  factory BudgetOverview(List<BudgetStatus> statuses, DateTime month, DateTime now) {
    var limit = 0, spent = 0, fixedLimit = 0, fixedSpent = 0;
    for (final s in statuses.where((s) => !s.isTypeBudget)) {
      if (s.isFixed) {
        fixedLimit += s.limit;
        fixedSpent += s.spent;
      } else {
        limit += s.limit;
        spent += s.spent;
      }
    }
    final isCurrentMonth = month.year == now.year && month.month == now.month;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    return BudgetOverview._(limit, spent, fixedLimit, fixedSpent, isCurrentMonth ? daysInMonth - now.day + 1 : 0);
  }

  const BudgetOverview._(this.limit, this.spent, this.fixedLimit, this.fixedSpent, this.daysLeft);

  /// Topes flexibles.
  final int limit;
  final int spent;

  /// Topes fijos.
  final int fixedLimit;
  final int fixedSpent;
  final int daysLeft;

  int get remaining => limit - spent;
  bool get hasFlexible => limit > 0;
  bool get hasFixed => fixedLimit > 0;
  bool get hasBudgets => hasFlexible || hasFixed;

  /// Lo que falta por pagar de los fijos (nunca negativo).
  int get fixedPending => fixedSpent >= fixedLimit ? 0 : fixedLimit - fixedSpent;

  /// Cuánto se puede gastar por día lo que queda del mes (0 si ya no queda).
  int get perDay => daysLeft <= 0 || remaining <= 0 ? 0 : remaining ~/ daysLeft;
}

/// Totales de un mes, para el resumen del dashboard.
class MonthSummary {
  factory MonthSummary.of(Iterable<Movement> movements) {
    var fijo = 0, variable = 0, hormiga = 0, nomina = 0, extra = 0;
    for (final m in movements) {
      switch (m.kind) {
        case MovementKind.expense:
          switch (m.expenseType) {
            case ExpenseType.fijo:
              fijo += m.amount;
            case ExpenseType.variable:
              variable += m.amount;
            case ExpenseType.hormiga:
              hormiga += m.amount;
            case null:
              break;
          }
        case MovementKind.income:
          if (m.incomeKind == IncomeKind.nomina) {
            nomina += m.amount;
          } else {
            extra += m.amount;
          }
        case MovementKind.transfer:
          break; // mover plata entre tus cuentas no es gastar ni ganar
      }
    }
    return MonthSummary._(fijo, variable, hormiga, nomina, extra);
  }

  const MonthSummary._(this.fijo, this.variable, this.hormiga, this.nomina, this.extra);

  final int fijo, variable, hormiga, nomina, extra;

  int get gastado => fijo + variable + hormiga;
  int get ingresos => nomina + extra;
}

/// Primer día del mes de [date].
DateTime monthOf(DateTime date) => DateTime(date.year, date.month);

/// Primer día del mes siguiente (límite exclusivo para consultas por mes).
DateTime nextMonth(DateTime month) => DateTime(month.year, month.month + 1);

/// Cuánto se gastó en una categoría.
class CategorySpending {
  const CategorySpending(this.categoryId, this.total);
  final int? categoryId;
  final int total;
}

/// Gastos agrupados por categoría, de mayor a menor (para la gráfica).
/// Ingresos y transferencias no cuentan.
List<CategorySpending> spendingByCategory(Iterable<Movement> movements) {
  final totals = <int?, int>{};
  for (final m in movements.where((m) => m.kind == MovementKind.expense)) {
    totals[m.categoryId] = (totals[m.categoryId] ?? 0) + m.amount;
  }
  return [for (final e in totals.entries) CategorySpending(e.key, e.value)]..sort((a, b) => b.total.compareTo(a.total));
}
