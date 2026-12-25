import 'package:drift/drift.dart';

import 'database.dart';

/// Todas las escrituras de la app pasan por aquí.
class FinanceRepository {
  FinanceRepository(this._db);
  final AppDatabase _db;

  // ---------------------------------------------------------------- Lectura

  Stream<List<Account>> watchAccounts({bool includeArchived = false}) {
    final q = _db.select(_db.accounts)..orderBy([(a) => OrderingTerm.asc(a.id)]);
    if (!includeArchived) q.where((a) => a.archived.equals(false));
    return q.watch();
  }

  Stream<List<ExpenseCategory>> watchCategories({bool includeArchived = false}) {
    final q = _db.select(_db.categories)..orderBy([(c) => OrderingTerm.asc(c.name)]);
    if (!includeArchived) q.where((c) => c.archived.equals(false));
    return q.watch();
  }

  /// Todos los movimientos, del más reciente al más antiguo.
  Stream<List<Movement>> watchMovements() {
    final q = _db.select(_db.movements)
      ..orderBy([(m) => OrderingTerm.desc(m.date), (m) => OrderingTerm.desc(m.id)]);
    return q.watch();
  }

  // ---------------------------------------------------------------- Cuentas

  Future<int> addAccount(String name, int initialBalance) {
    return _db.into(_db.accounts).insert(
          AccountsCompanion.insert(name: name, initialBalance: Value(initialBalance)),
        );
  }

  /// Sin movimientos se borra; con movimientos se archiva para no perder historial.
  /// Devuelve `true` si se archivó.
  Future<bool> removeAccount(int id) {
    return _db.transaction(() async {
      final used = await (_db.select(_db.movements)
            ..where((m) => m.accountId.equals(id) | m.toAccountId.equals(id))
            ..limit(1))
          .getSingleOrNull();
      if (used == null) {
        await (_db.delete(_db.accounts)..where((a) => a.id.equals(id))).go();
        return false;
      }
      await (_db.update(_db.accounts)..where((a) => a.id.equals(id)))
          .write(const AccountsCompanion(archived: Value(true)));
      return true;
    });
  }

  // ------------------------------------------------------------- Categorías

  Future<int> addCategory(String name, String icon, int color) {
    return _db.into(_db.categories).insert(
          CategoriesCompanion.insert(name: name, icon: Value(icon), color: color),
        );
  }

  Future<void> updateCategory(int id, {required String name, required String icon, required int color}) {
    return (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
          CategoriesCompanion(name: Value(name), icon: Value(icon), color: Value(color)),
        );
  }

  /// Sin gastos se borra; con gastos se archiva (deja de salir al registrar,
  /// pero los gastos viejos la siguen mostrando). Devuelve `true` si se archivó.
  Future<bool> removeCategory(int id) {
    return _db.transaction(() async {
      final used = await (_db.select(_db.movements)
            ..where((m) => m.categoryId.equals(id))
            ..limit(1))
          .getSingleOrNull();
      if (used == null) {
        await (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
        return false;
      }
      await (_db.update(_db.categories)..where((c) => c.id.equals(id)))
          .write(const CategoriesCompanion(archived: Value(true)));
      return true;
    });
  }

  // ----------------------------------------------------------- Movimientos

  /// Crea (si `id` es null) o actualiza un movimiento.
  /// Valida que los campos correspondan al tipo de movimiento.
  Future<void> saveMovement({
    int? id,
    required MovementKind kind,
    required int amount,
    required DateTime date,
    required int accountId,
    String title = '',
    int? toAccountId,
    int? categoryId,
    ExpenseType? expenseType,
    IncomeKind? incomeKind,
  }) async {
    if (amount <= 0) throw ArgumentError.value(amount, 'amount', 'debe ser mayor que 0');
    switch (kind) {
      case MovementKind.expense:
        if (categoryId == null || expenseType == null) {
          throw ArgumentError('Un gasto necesita categoría y tipo');
        }
      case MovementKind.income:
        if (incomeKind == null) throw ArgumentError('Un ingreso necesita indicar si es nómina o extra');
      case MovementKind.transfer:
        if (toAccountId == null || toAccountId == accountId) {
          throw ArgumentError('Una transferencia necesita una cuenta destino distinta');
        }
    }

    // Solo se guardan los campos que aplican a cada tipo.
    final row = MovementsCompanion(
      id: id == null ? const Value.absent() : Value(id),
      kind: Value(kind),
      amount: Value(amount),
      date: Value(date),
      title: Value(title.trim()),
      accountId: Value(accountId),
      toAccountId: Value(kind == MovementKind.transfer ? toAccountId : null),
      categoryId: Value(kind == MovementKind.expense ? categoryId : null),
      expenseType: Value(kind == MovementKind.expense ? expenseType : null),
      incomeKind: Value(kind == MovementKind.income ? incomeKind : null),
    );
    await _db.into(_db.movements).insertOnConflictUpdate(row);
  }

  /// Borra un movimiento y lo devuelve para poder deshacer.
  Future<Movement?> deleteMovement(int id) {
    return _db.transaction(() async {
      final movement = await (_db.select(_db.movements)..where((m) => m.id.equals(id))).getSingleOrNull();
      if (movement != null) await (_db.delete(_db.movements)..where((m) => m.id.equals(id))).go();
      return movement;
    });
  }

  /// Vuelve a guardar un movimiento borrado, con su id original.
  Future<void> restoreMovement(Movement movement) {
    return _db.into(_db.movements).insert(movement);
  }
}

/// Saldo actual de cada cuenta: accountId -> pesos.
/// Función pura (sin base de datos) para poder probarla fácil.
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

/// Totales de un mes, para el resumen del dashboard.
class MonthSummary {
  int fijo = 0, variable = 0, hormiga = 0;
  int nomina = 0, extra = 0;

  int get gastado => fijo + variable + hormiga;
  int get ingresos => nomina + extra;

  MonthSummary.of(Iterable<Movement> movements) {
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
  }
}
