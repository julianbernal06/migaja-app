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
  /// (Si es fijo o no lo decide la categoría, no el tope.)
  Future<void> set({int? categoryId, ExpenseType? expenseType, required int amount}) {
    if ((categoryId == null) == (expenseType == null)) {
      throw const ValidationException('Un tope es de una categoría o de un tipo de gasto, no de ambos');
    }
    return _db.transaction(() async {
      await (_db.delete(_db.budgets)
            ..where((b) => categoryId != null ? b.categoryId.equals(categoryId) : b.expenseType.equalsValue(expenseType)))
          .go();
      if (amount > 0) {
        await _db.into(_db.budgets).insert(BudgetsCompanion.insert(
              categoryId: Value(categoryId),
              expenseType: Value(expenseType),
              amount: amount,
            ));
      }
    });
  }
}
