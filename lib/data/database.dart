import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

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
}

/// Historial único de dinero: gastos, ingresos y transferencias.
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

  /// v1: cuentas, categorías, movimientos. v2: presupuestos y ajustes.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await batch((b) => b.insertAll(categories, defaultCategories));
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(budgets);
            await m.createTable(settings);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

/// Categorías con las que arranca la app (se pueden editar o quitar).
final defaultCategories = [
  for (final (name, icon, color) in const [
    ('Arriendo', 'casa', 0xFF5C6BC0),
    ('Servicios Públicos', 'servicios', 0xFFFFA726),
    ('Internet', 'internet', 0xFF29B6F6),
    ('Alimentación', 'comida', 0xFF66BB6A),
    ('Transporte', 'transporte', 0xFF8D6E63),
    ('Universidad', 'universidad', 0xFF7E57C2),
    ('Ocio', 'ocio', 0xFFEC407A),
    ('Otro', 'otro', 0xFF78909C),
  ])
    CategoriesCompanion.insert(name: name, icon: Value(icon), color: color),
];
