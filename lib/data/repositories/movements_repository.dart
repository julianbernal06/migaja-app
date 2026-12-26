import 'package:drift/drift.dart';
import 'package:gastos_hormiga/core/errors.dart';
import 'package:gastos_hormiga/data/database.dart';

class MovementsRepository {
  MovementsRepository(this._db);
  final AppDatabase _db;

  /// Movimientos con fecha en [start, end), del más reciente al más antiguo.
  /// Se consulta por rango (y no todo el historial) para que la app siga
  /// rápida con años de datos.
  Stream<List<Movement>> watchBetween(DateTime start, DateTime end) => _between(start, end).watch();

  Future<List<Movement>> between(DateTime start, DateTime end) => _between(start, end).get();

  SimpleSelectStatement<$MovementsTable, Movement> _between(DateTime start, DateTime end) =>
      _db.select(_db.movements)
        ..where((m) => m.date.isBiggerOrEqualValue(start) & m.date.isSmallerThanValue(end))
        ..orderBy([(m) => OrderingTerm.desc(m.date), (m) => OrderingTerm.desc(m.id)]);

  /// Último gasto registrado (opcionalmente de una categoría). Sirve para
  /// sugerir la categoría y el tipo al registrar uno nuevo.
  Future<Movement?> lastExpense({int? categoryId}) {
    final q = _db.select(_db.movements)
      ..where((m) {
        final esGasto = m.kind.equalsValue(MovementKind.expense);
        return categoryId == null ? esGasto : esGasto & m.categoryId.equals(categoryId);
      })
      ..orderBy([(m) => OrderingTerm.desc(m.date), (m) => OrderingTerm.desc(m.id)])
      ..limit(1);
    return q.getSingleOrNull();
  }

  Future<Movement?> byId(int id) => (_db.select(_db.movements)..where((m) => m.id.equals(id))).getSingleOrNull();

  /// Crea (si `id` es null) o actualiza un movimiento y devuelve su id.
  /// Lanza [ValidationException] si los campos no corresponden al tipo.
  Future<int> save({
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
    if (amount <= 0) throw const ValidationException('El monto debe ser mayor que \$0');
    switch (kind) {
      case MovementKind.expense:
        if (categoryId == null || expenseType == null) {
          throw const ValidationException('Un gasto necesita categoría y tipo');
        }
      case MovementKind.income:
        if (incomeKind == null) throw const ValidationException('Un ingreso necesita indicar si es nómina o extra');
      case MovementKind.transfer:
        if (toAccountId == null || toAccountId == accountId) {
          throw const ValidationException('Una transferencia necesita una cuenta destino distinta');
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
    if (id == null) return _db.into(_db.movements).insert(row);
    await _db.update(_db.movements).replace(row); // replace ubica la fila por su id
    return id;
  }

  /// Borra un movimiento y lo devuelve para poder deshacer.
  Future<Movement?> delete(int id) {
    return _db.transaction(() async {
      final movement = await byId(id);
      if (movement != null) await (_db.delete(_db.movements)..where((m) => m.id.equals(id))).go();
      return movement;
    });
  }

  /// Vuelve a guardar un movimiento borrado, con su id original.
  Future<void> restore(Movement movement) => _db.into(_db.movements).insert(movement);
}
