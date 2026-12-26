import 'package:drift/drift.dart';
import 'package:gastos_hormiga/core/errors.dart';
import 'package:gastos_hormiga/data/database.dart';

class BudgetsRepository {
  BudgetsRepository(this._db);
  final AppDatabase _db;

  Stream<List<Budget>> watch() => _db.select(_db.budgets).watch();

  Future<List<Budget>> all() => _db.select(_db.budgets).get();

  /// Pone el tope mensual de una categoría o de un tipo de gasto.
  /// Con `amount <= 0` se quita el tope.
  ///
  /// [fixed]: si es un gasto fijo. Si se omite (null), se conserva lo que
  /// tenía; así cambiar solo el monto (ej. desde el cierre de mes) no le
  /// quita la marca de fijo.
  Future<void> set({int? categoryId, ExpenseType? expenseType, required int amount, bool? fixed}) {
    if ((categoryId == null) == (expenseType == null)) {
      throw const ValidationException('Un tope es de una categoría o de un tipo de gasto, no de ambos');
    }
    return _db.transaction(() async {
      final query = _db.select(_db.budgets)
        ..where((b) => categoryId != null ? b.categoryId.equals(categoryId) : b.expenseType.equalsValue(expenseType));
      final previous = await query.getSingleOrNull();
      if (previous != null) await (_db.delete(_db.budgets)..where((b) => b.id.equals(previous.id))).go();
      if (amount > 0) {
        await _db.into(_db.budgets).insert(BudgetsCompanion.insert(
              categoryId: Value(categoryId),
              expenseType: Value(expenseType),
              amount: amount,
              // El tope de antojos nunca es fijo.
              fixed: Value(expenseType == null && (fixed ?? previous?.fixed ?? false)),
            ));
      }
    });
  }
}
