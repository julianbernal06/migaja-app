import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/data/repositories/accounts_repository.dart';
import 'package:gastos_hormiga/data/repositories/budgets_repository.dart';
import 'package:gastos_hormiga/data/repositories/categories_repository.dart';
import 'package:gastos_hormiga/data/repositories/movements_repository.dart';
import 'package:gastos_hormiga/data/repositories/settings_repository.dart';

export 'package:gastos_hormiga/data/repositories/accounts_repository.dart';
export 'package:gastos_hormiga/data/repositories/budgets_repository.dart';
export 'package:gastos_hormiga/data/repositories/categories_repository.dart';
export 'package:gastos_hormiga/data/repositories/movements_repository.dart';
export 'package:gastos_hormiga/data/repositories/settings_repository.dart';

/// Punto de entrada a los datos: un repositorio por dominio.
///
/// Es lo único que la interfaz y los servicios usan para leer o escribir;
/// nadie fuera de `data/` toca la base de datos directamente.
class AppRepositories {
  AppRepositories(this._db)
      : accounts = AccountsRepository(_db),
        categories = CategoriesRepository(_db),
        movements = MovementsRepository(_db),
        budgets = BudgetsRepository(_db),
        settings = SettingsRepository(_db);

  final AppDatabase _db;
  final AccountsRepository accounts;
  final CategoriesRepository categories;
  final MovementsRepository movements;
  final BudgetsRepository budgets;
  final SettingsRepository settings;

  /// Ejecuta varias escrituras como una sola (todo o nada), aunque sean de
  /// repositorios distintos.
  Future<T> transaction<T>(Future<T> Function() action) => _db.transaction(action);
}
