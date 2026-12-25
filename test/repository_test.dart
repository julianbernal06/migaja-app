// Prueba la base de datos real (SQLite en memoria) con las mismas consultas de la app.
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/data/repository.dart';
import 'package:gastos_hormiga/providers.dart';

void main() {
  late AppDatabase db;
  late FinanceRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = FinanceRepository(db);
  });

  tearDown(() => db.close());

  Future<int> saldo(int accountId) async => computeBalances(
        await db.select(db.accounts).get(),
        await db.select(db.movements).get(),
      )[accountId]!;

  Future<int> categoriaId(String name) async =>
      (await (db.select(db.categories)..where((c) => c.name.equals(name))).getSingle()).id;

  test('arranca con las categorías por defecto', () async {
    final cats = await db.select(db.categories).get();
    expect(cats.map((c) => c.name), containsAll(['Arriendo', 'Alimentación', 'Universidad', 'Otro']));
  });

  test('las consultas que observan los providers funcionan', () async {
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    final providers = [accountsProvider, allAccountsProvider, categoriesProvider, allCategoriesProvider, movementsProvider];
    // listen (no read): en Riverpod 3 un provider sin oyentes queda pausado.
    for (final p in providers) {
      container.listen(p, (_, _) {});
    }
    for (final p in providers) {
      await expectLater(container.read(p.future), completes);
    }
  });

  test('saldo con ingresos, gastos y transferencias', () async {
    final nequi = await repo.addAccount('Nequi', 100000);
    final efectivo = await repo.addAccount('Efectivo', 0);
    final comida = await categoriaId('Alimentación');
    final hoy = DateTime(2026, 12, 25);

    await repo.saveMovement(kind: MovementKind.income, amount: 2000000, date: hoy, accountId: nequi, incomeKind: IncomeKind.nomina);
    await repo.saveMovement(
        kind: MovementKind.expense, amount: 3000, date: hoy, accountId: nequi, title: 'Tinto',
        categoryId: comida, expenseType: ExpenseType.hormiga);
    await repo.saveMovement(kind: MovementKind.transfer, amount: 50000, date: hoy, accountId: nequi, toAccountId: efectivo);

    expect(await saldo(nequi), 100000 + 2000000 - 3000 - 50000);
    expect(await saldo(efectivo), 50000);

    final summary = MonthSummary.of(await db.select(db.movements).get());
    expect(summary.nomina, 2000000);
    expect(summary.hormiga, 3000);
    expect(summary.gastado, 3000); // la transferencia no cuenta como gasto
  });

  test('editar un gasto cambia monto y fecha sin duplicarlo', () async {
    final nequi = await repo.addAccount('Nequi', 10000);
    final comida = await categoriaId('Alimentación');
    await repo.saveMovement(
        kind: MovementKind.expense, amount: 3000, date: DateTime(2026, 12, 25), accountId: nequi, title: 'Tinto',
        categoryId: comida, expenseType: ExpenseType.hormiga);
    final original = await db.select(db.movements).getSingle();

    await repo.saveMovement(
        id: original.id, kind: MovementKind.expense, amount: 4500, date: DateTime(2026, 12, 24), accountId: nequi,
        title: 'Tinto grande', categoryId: comida, expenseType: ExpenseType.hormiga);

    final editado = await db.select(db.movements).getSingle();
    expect(editado.amount, 4500);
    expect(editado.date, DateTime(2026, 12, 24));
    expect(await saldo(nequi), 5500);
  });

  test('borrar y deshacer restaura el saldo', () async {
    final nequi = await repo.addAccount('Nequi', 10000);
    await repo.saveMovement(kind: MovementKind.income, amount: 5000, date: DateTime.now(), accountId: nequi, incomeKind: IncomeKind.extra);
    final m = await db.select(db.movements).getSingle();

    final borrado = await repo.deleteMovement(m.id);
    expect(await saldo(nequi), 10000);
    await repo.restoreMovement(borrado!);
    expect(await saldo(nequi), 15000);
  });

  test('rechaza movimientos inválidos', () async {
    final nequi = await repo.addAccount('Nequi', 0);
    final now = DateTime.now();
    expect(() => repo.saveMovement(kind: MovementKind.income, amount: 0, date: now, accountId: nequi, incomeKind: IncomeKind.extra),
        throwsArgumentError);
    expect(() => repo.saveMovement(kind: MovementKind.expense, amount: 100, date: now, accountId: nequi), throwsArgumentError);
    expect(() => repo.saveMovement(kind: MovementKind.transfer, amount: 100, date: now, accountId: nequi, toAccountId: nequi),
        throwsArgumentError);
  });

  test('cuentas y categorías usadas se archivan; sin uso se borran', () async {
    final vacia = await repo.addAccount('Vacía', 0);
    final usada = await repo.addAccount('Usada', 50000);
    final gym = await repo.addCategory('Gimnasio', 'gimnasio', 0xFF26A69A);
    final mascota = await repo.addCategory('Mascota', 'mascota', 0xFF8D6E63);
    await repo.saveMovement(
        kind: MovementKind.expense, amount: 80000, date: DateTime.now(), accountId: usada,
        categoryId: gym, expenseType: ExpenseType.fijo, title: 'Mensualidad');

    expect(await repo.removeAccount(vacia), isFalse);
    expect(await repo.removeAccount(usada), isTrue);
    expect(await repo.removeCategory(mascota), isFalse);
    expect(await repo.removeCategory(gym), isTrue);

    expect(await (db.select(db.accounts)..where((a) => a.id.equals(vacia))).getSingleOrNull(), isNull);
    expect((await (db.select(db.accounts)..where((a) => a.id.equals(usada))).getSingle()).archived, isTrue);
    expect((await (db.select(db.categories)..where((c) => c.id.equals(gym))).getSingle()).archived, isTrue);
    expect(await db.select(db.movements).get(), hasLength(1)); // el historial se conserva
  });

  test('editar una categoría cambia nombre, ícono y color', () async {
    final id = await repo.addCategory('Gym', 'otro', 0xFF000000);
    await repo.updateCategory(id, name: 'Gimnasio', icon: 'gimnasio', color: 0xFF26A69A);
    final c = await (db.select(db.categories)..where((c) => c.id.equals(id))).getSingle();
    expect((c.name, c.icon, c.color), ('Gimnasio', 'gimnasio', 0xFF26A69A));
  });
}
