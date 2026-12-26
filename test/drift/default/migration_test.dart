// Tests de migración de la base de datos.
//
// Las fotos de cada versión del esquema están en drift_schemas/ y el código
// de `generated/` lo crea `dart run drift_dev make-migrations`. Al agregar una
// versión nueva: correr ese comando y sumar aquí un test de datos si la
// migración transforma columnas existentes.
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/data/database.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v5.dart' as v5;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  group('cada migración produce exactamente el esquema esperado', () {
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      for (final toVersion in versions.skip(i + 1)) {
        test('v$fromVersion → v$toVersion', () async {
          final schema = await verifier.schemaAt(fromVersion);
          final db = AppDatabase(schema.newConnection());
          await verifier.migrateAndValidate(db, toVersion);
          await db.close();
        });
      }
    }
  });

  // Fecha en segundos Unix, como la guarda Drift por defecto.
  final fecha = DateTime(2026, 12, 10).millisecondsSinceEpoch ~/ 1000;

  test('v1 → v3 conserva cuentas, categorías y movimientos', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 3,
      createOld: v1.DatabaseAtV1.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.accounts, [const v1.AccountsData(id: 1, name: 'Nequi', initialBalance: 50000, archived: 0)]);
        batch.insertAll(oldDb.categories, [const v1.CategoriesData(id: 1, name: 'Ocio', icon: 'ocio', color: 0xFFEC407A, archived: 0)]);
        batch.insertAll(oldDb.movements, [
          v1.MovementsData(
              id: 1, kind: 'expense', amount: 3000, date: fecha, title: 'Tinto', accountId: 1, categoryId: 1, expenseType: 'hormiga'),
          v1.MovementsData(id: 2, kind: 'income', amount: 900000, date: fecha, title: '', accountId: 1, incomeKind: 'nomina'),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.accounts).get(),
            [const v3.AccountsData(id: 1, name: 'Nequi', initialBalance: 50000, archived: 0)]);
        expect(await newDb.select(newDb.categories).get(),
            [const v3.CategoriesData(id: 1, name: 'Ocio', icon: 'ocio', color: 0xFFEC407A, archived: 0)]);
        expect(await newDb.select(newDb.movements).get(), [
          v3.MovementsData(
              id: 1, kind: 'expense', amount: 3000, date: fecha, title: 'Tinto', accountId: 1, categoryId: 1, expenseType: 'hormiga'),
          v3.MovementsData(id: 2, kind: 'income', amount: 900000, date: fecha, title: '', accountId: 1, incomeKind: 'nomina'),
        ]);
        // Las tablas nuevas de v2 quedan vacías y listas para usar.
        expect(await newDb.select(newDb.budgets).get(), isEmpty);
        expect(await newDb.select(newDb.settings).get(), isEmpty);
      },
    );
  });

  test('v3 → v4 marca como fijos y apartados lo que creó el asistente, y nada más', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.accounts, [
          const v3.AccountsData(id: 1, name: 'Nequi', initialBalance: 100000, archived: 0),
          const v3.AccountsData(id: 2, name: 'Universidad', initialBalance: 0, archived: 0),
        ]);
        batch.insertAll(oldDb.categories, [
          const v3.CategoriesData(id: 1, name: 'Aporte a la casa', icon: 'casa', color: 0, archived: 0),
          const v3.CategoriesData(id: 2, name: 'Comida fuera', icon: 'comida', color: 0, archived: 0),
        ]);
        batch.insertAll(oldDb.budgets, [
          const v3.BudgetsData(id: 1, categoryId: 1, amount: 900000),
          const v3.BudgetsData(id: 2, categoryId: 2, amount: 120000),
          const v3.BudgetsData(id: 3, expenseType: 'hormiga', amount: 85000),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.accounts).get(), [
          const v4.AccountsData(id: 1, name: 'Nequi', initialBalance: 100000, archived: 0, reserved: 0),
          const v4.AccountsData(id: 2, name: 'Universidad', initialBalance: 0, archived: 0, reserved: 1),
        ]);
        expect(await newDb.select(newDb.budgets).get(), [
          const v4.BudgetsData(id: 1, categoryId: 1, amount: 900000, fixed: 1),
          const v4.BudgetsData(id: 2, categoryId: 2, amount: 120000, fixed: 0),
          const v4.BudgetsData(id: 3, expenseType: 'hormiga', amount: 85000, fixed: 0),
        ]);
      },
    );
  });

  test('v4 → v5 pasa lo fijo de los topes a las categorías', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 5,
      createOld: v4.DatabaseAtV4.new,
      createNew: v5.DatabaseAtV5.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.categories, [
          const v4.CategoriesData(id: 1, name: 'Moto', icon: 'moto', color: 0, archived: 0), // tope fijo
          const v4.CategoriesData(id: 2, name: 'Comida fuera', icon: 'comida', color: 0, archived: 0), // tope flexible
          const v4.CategoriesData(id: 3, name: 'Arriendo', icon: 'casa', color: 0, archived: 0), // fija de fábrica
          const v4.CategoriesData(id: 4, name: 'Ocio', icon: 'ocio', color: 0, archived: 0), // sin tope
        ]);
        batch.insertAll(oldDb.budgets, [
          const v4.BudgetsData(id: 1, categoryId: 1, amount: 160000, fixed: 1),
          const v4.BudgetsData(id: 2, categoryId: 2, amount: 120000, fixed: 0),
          const v4.BudgetsData(id: 3, expenseType: 'hormiga', amount: 85000, fixed: 0),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.categories).get(), [
          const v5.CategoriesData(id: 1, name: 'Moto', icon: 'moto', color: 0, archived: 0, fixed: 1),
          const v5.CategoriesData(id: 2, name: 'Comida fuera', icon: 'comida', color: 0, archived: 0, fixed: 0),
          const v5.CategoriesData(id: 3, name: 'Arriendo', icon: 'casa', color: 0, archived: 0, fixed: 1),
          const v5.CategoriesData(id: 4, name: 'Ocio', icon: 'ocio', color: 0, archived: 0, fixed: 0),
        ]);
        // Los topes se conservan (ya sin la columna "fixed").
        expect(await newDb.select(newDb.budgets).get(), [
          const v5.BudgetsData(id: 1, categoryId: 1, amount: 160000),
          const v5.BudgetsData(id: 2, categoryId: 2, amount: 120000),
          const v5.BudgetsData(id: 3, expenseType: 'hormiga', amount: 85000),
        ]);
      },
    );
  });

  test('v2 → v3 conserva presupuestos y ajustes', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.categories, [const v2.CategoriesData(id: 1, name: 'Ocio', icon: 'ocio', color: 0, archived: 0)]);
        batch.insertAll(oldDb.budgets, [
          const v2.BudgetsData(id: 1, categoryId: 1, amount: 100000),
          const v2.BudgetsData(id: 2, expenseType: 'hormiga', amount: 80000),
        ]);
        batch.insertAll(oldDb.settings, [const v2.SettingsData(key: 'roast.level', value: 'suave')]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.budgets).get(), [
          const v3.BudgetsData(id: 1, categoryId: 1, amount: 100000),
          const v3.BudgetsData(id: 2, expenseType: 'hormiga', amount: 80000),
        ]);
        expect(await newDb.select(newDb.settings).get(), [const v3.SettingsData(key: 'roast.level', value: 'suave')]);
      },
    );
  });
}
