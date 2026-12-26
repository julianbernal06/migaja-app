import 'package:drift/drift.dart';
import 'package:gastos_hormiga/data/database.dart';

class CategoriesRepository {
  CategoriesRepository(this._db);
  final AppDatabase _db;

  Stream<List<ExpenseCategory>> watch({bool includeArchived = false}) {
    final q = _db.select(_db.categories)..orderBy([(c) => OrderingTerm.asc(c.name)]);
    if (!includeArchived) q.where((c) => c.archived.equals(false));
    return q.watch();
  }

  Future<ExpenseCategory?> byId(int id) =>
      (_db.select(_db.categories)..where((c) => c.id.equals(id))).getSingleOrNull();

  /// Categoría con ese nombre (sin importar mayúsculas), incluso archivada.
  Future<ExpenseCategory?> byName(String name) async {
    final lower = name.toLowerCase();
    return (await _db.select(_db.categories).get()).where((c) => c.name.toLowerCase() == lower).firstOrNull;
  }

  /// [fixed]: categoría de gasto fijo (arriendo, cuotas...).
  Future<int> add(String name, String icon, int color, {bool fixed = false}) => _db
      .into(_db.categories)
      .insert(CategoriesCompanion.insert(name: name, icon: Value(icon), color: color, fixed: Value(fixed)));

  /// Si [fixed] es null, se conserva lo que tenía.
  Future<void> update(int id, {required String name, required String icon, required int color, bool? fixed}) =>
      (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(CategoriesCompanion(
        name: Value(name),
        icon: Value(icon),
        color: Value(color),
        fixed: fixed == null ? const Value.absent() : Value(fixed),
      ));

  Future<void> setFixed(int id, bool fixed) =>
      (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(CategoriesCompanion(fixed: Value(fixed)));

  /// ¿Algún gasto usa esta categoría?
  Future<bool> hasMovements(int id) async =>
      await (_db.select(_db.movements)
            ..where((m) => m.categoryId.equals(id))
            ..limit(1))
          .getSingleOrNull() !=
      null;

  Future<void> unarchive(int id) => (_db.update(_db.categories)..where((c) => c.id.equals(id)))
      .write(const CategoriesCompanion(archived: Value(false)));

  /// Sin gastos se borra; con gastos se archiva (deja de salir al registrar,
  /// pero los gastos viejos la siguen mostrando). Devuelve `true` si se archivó.
  Future<bool> remove(int id) {
    return _db.transaction(() async {
      final used = await (_db.select(_db.movements)
            ..where((m) => m.categoryId.equals(id))
            ..limit(1))
          .getSingleOrNull();
      if (used == null) {
        // Un tope de una categoría que se borra ya no tiene sentido.
        await (_db.delete(_db.budgets)..where((b) => b.categoryId.equals(id))).go();
        await (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
        return false;
      }
      await (_db.update(_db.categories)..where((c) => c.id.equals(id)))
          .write(const CategoriesCompanion(archived: Value(true)));
      return true;
    });
  }
}
