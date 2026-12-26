import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:gastos_hormiga/data/database.steps.dart';

part 'database.g.dart';

/// Qué es un movimiento de dinero.
enum MovementKind { expense, income, transfer }

/// Clasificación de un gasto (la idea central de la app).
enum ExpenseType { fijo, variable, hormiga }

/// De dónde vino un ingreso.
enum IncomeKind { nomina, extra }

/// Cuenta o bolsillo de dinero (Efectivo, Nequi, Bancolombia...).
///
/// El saldo NO se guarda: se calcula como saldo inicial + ingresos − gastos
/// ± transferencias (ver `computeBalances`).
class Accounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();

  /// Las cuentas con movimientos no se borran, se archivan.
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  /// Cuenta de apartado o ahorro (v4): su plata no cuenta como "disponible"
  /// para el día a día.
  BoolColumn get reserved => boolean().withDefault(const Constant(false))();
}

/// Categorías de gasto que el usuario crea y edita.
@DataClassName('ExpenseCategory') // "Category" choca con una clase de Flutter
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40)();

  /// Clave de un ícono de `categoryIcons` (category_style.dart).
  TextColumn get icon => text().withDefault(const Constant('otro'))();

  /// Color ARGB.
  IntColumn get color => integer()();

  /// Las categorías ya usadas no se borran, se archivan.
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  /// Categoría de gasto fijo (v5): arriendo, cuotas, moto... Se paga sí o sí,
  /// así que no entra en el "cuánto puedes gastar al día". Sus gastos quedan
  /// como tipo "fijo" automáticamente.
  BoolColumn get fixed => boolean().withDefault(const Constant(false))();
}

/// Historial único de dinero: gastos, ingresos y transferencias.
///
/// Índices (v3): las consultas por mes filtran por fecha y los saldos por
/// cuenta; sin índice, SQLite recorre toda la tabla cada vez.
@TableIndex(name: 'movements_date', columns: {#date})
@TableIndex(name: 'movements_account', columns: {#accountId})
@TableIndex(name: 'movements_to_account', columns: {#toAccountId})
@TableIndex(name: 'movements_category', columns: {#categoryId})
class Movements extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => textEnum<MovementKind>()();

  /// Pesos enteros, siempre positivos; el [kind] dice si suma o resta.
  // ignore: recursive_getters (patrón de Drift para restricciones CHECK)
  IntColumn get amount => integer().check(amount.isBiggerThanValue(0))();
  DateTimeColumn get date => dateTime()();

  /// Descripción del gasto o nota del ingreso.
  TextColumn get title => text().withDefault(const Constant(''))();

  /// Cuenta de donde sale (gasto/transferencia) o a donde entra (ingreso).
  IntColumn get accountId => integer().references(Accounts, #id)();

  /// Solo transferencias: cuenta destino.
  IntColumn get toAccountId => integer().nullable().references(Accounts, #id)();

  /// Solo gastos.
  IntColumn get categoryId => integer().nullable().references(Categories, #id)();
  TextColumn get expenseType => textEnum<ExpenseType>().nullable()();

  /// Solo ingresos.
  TextColumn get incomeKind => textEnum<IncomeKind>().nullable()();
}

/// Tope mensual de gasto. Aplica a una categoría O a un tipo de gasto
/// (ej. tope para todo lo "hormiga", sin importar la categoría).
/// Se repite igual cada mes hasta que se cambie.
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().nullable().unique().references(Categories, #id)();
  TextColumn get expenseType => textEnum<ExpenseType>().nullable().unique()();
  IntColumn get amount => integer()();

  @override
  List<String> get customConstraints => [
        // exactamente uno de los dos
        'CHECK ((category_id IS NULL) <> (expense_type IS NULL))',
        'CHECK (amount > 0)',
      ];
}

/// Preferencias sencillas clave → valor (ej. nivel de los comentarios).
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Accounts, Categories, Movements, Budgets, Settings])
class AppDatabase extends _$AppDatabase {
  /// Sin argumentos abre la base del teléfono; los tests pasan una en memoria.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'gastos_hormiga'));

  /// Historial del esquema (las fotos de cada versión están en drift_schemas/):
  /// - v1: cuentas, categorías, movimientos.
  /// - v2: presupuestos y ajustes.
  /// - v3: índices en movimientos.
  /// - v4: cuentas de apartado y topes fijos.
  /// - v5: lo fijo pasa de los topes a las categorías.
  ///
  /// Para cambiar el esquema: subir este número, agregar el paso en
  /// `onUpgrade` y correr `dart run drift_dev make-migrations` (ver README).
  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await batch((b) => b.insertAll(categories, defaultCategories));
        },
        // Un paso por versión, generado y verificado por drift_dev.
        onUpgrade: stepByStep(
          from1To2: (m, schema) async {
            await m.createTable(schema.budgets);
            await m.createTable(schema.settings);
          },
          from2To3: (m, schema) async {
            await m.createIndex(schema.movementsDate);
            await m.createIndex(schema.movementsAccount);
            await m.createIndex(schema.movementsToAccount);
            await m.createIndex(schema.movementsCategory);
          },
          from3To4: (m, schema) async {
            await m.addColumn(schema.accounts, schema.accounts.reserved);
            await m.addColumn(schema.budgets, schema.budgets.fixed);
            // Quien usó el asistente en v3 tiene cuentas y topes creados por él:
            // se reconocen por su nombre y se marcan, para no tener que
            // repetir el asistente. Lo creado a mano no se toca.
            await customStatement(
              "UPDATE accounts SET reserved = 1 WHERE name IN "
              "('Ahorro', 'Universidad', 'Apartado moto', 'Apartado carro')",
            );
            await customStatement(
              "UPDATE budgets SET fixed = 1 WHERE category_id IN (SELECT id FROM categories WHERE name IN "
              "('Aporte a la casa', 'Arriendo', 'Vivienda', 'Servicios Públicos', 'Mercado', 'Celular', "
              "'Transporte', 'Moto', 'Carro', 'Universidad', 'Deudas'))",
            );
          },
          from4To5: (m, schema) async {
            await m.addColumn(schema.categories, schema.categories.fixed);
            // Lo que estaba marcado como fijo en los topes pasa a la categoría,
            // y las categorías de fábrica que son fijas por naturaleza también.
            await customStatement(
              "UPDATE categories SET fixed = 1 WHERE id IN (SELECT category_id FROM budgets WHERE fixed = 1) "
              "OR name IN ('Arriendo', 'Servicios Públicos', 'Internet', 'Universidad')",
            );
            // Se reconstruye la tabla de topes sin la columna "fixed".
            await m.alterTable(TableMigration(schema.budgets));
          },
        ),
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

/// Categorías con las que arranca la app (se pueden editar o quitar).
final defaultCategories = [
  for (final (name, icon, color, fixed) in const [
    ('Arriendo', 'casa', 0xFF5C6BC0, true),
    ('Servicios Públicos', 'servicios', 0xFFFFA726, true),
    ('Internet', 'internet', 0xFF29B6F6, true),
    ('Alimentación', 'comida', 0xFF66BB6A, false),
    ('Transporte', 'transporte', 0xFF8D6E63, false),
    ('Universidad', 'universidad', 0xFF7E57C2, true),
    ('Ocio', 'ocio', 0xFFEC407A, false),
    ('Otro', 'otro', 0xFF78909C, false),
  ])
    CategoriesCompanion.insert(name: name, icon: Value(icon), color: color, fixed: Value(fixed)),
];
