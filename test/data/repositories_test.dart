// Prueba la base de datos real (SQLite en memoria) con las mismas consultas de la app.
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/errors.dart';
import 'package:gastos_hormiga/data/app_repositories.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';

void main() {
  late AppDatabase db;
  late AppRepositories repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = AppRepositories(db);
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
    Future<void> check<T>(StreamProvider<T> p) async {
      // listen (no read): en Riverpod 3 un provider sin oyentes queda pausado.
      container.listen(p, (_, _) {});
      await expectLater(container.read(p.future), completes);
    }

    await check(accountsProvider);
    await check(allAccountsProvider);
    await check(categoriesProvider);
    await check(allCategoriesProvider);
    await check(budgetsProvider);
    await check(settingsProvider);
    await check(movementsInMonthProvider(DateTime(2026, 12)));
  });

  test('los saldos calculados en SQL coinciden con el cálculo en Dart', () async {
    final nequi = await repo.accounts.add('Nequi', 100000);
    final efectivo = await repo.accounts.add('Efectivo', 5000);
    final viejo = await repo.accounts.add('Viejo', 1000);
    final comida = await categoriaId('Alimentación');
    final d = DateTime(2026, 12, 10);
    await repo.movements.save(kind: MovementKind.income, amount: 300000, date: d, accountId: nequi, incomeKind: IncomeKind.nomina);
    await repo.movements.save(
        kind: MovementKind.expense, amount: 12000, date: d, accountId: efectivo, categoryId: comida, expenseType: ExpenseType.variable);
    await repo.movements.save(kind: MovementKind.transfer, amount: 40000, date: d, accountId: nequi, toAccountId: efectivo);
    await repo.movements.save(kind: MovementKind.transfer, amount: 500, date: d, accountId: nequi, toAccountId: viejo);
    await repo.accounts.remove(viejo); // archivada: no debe aparecer

    final sql = await repo.accounts.balances();
    final dart = computeBalances(await repo.accounts.active(), await db.select(db.movements).get());
    expect(sql, dart);
    expect(sql, {nequi: 100000 + 300000 - 40000 - 500, efectivo: 5000 - 12000 + 40000});
  });

  test('quitar una categoría sin gastos pero con tope también quita el tope', () async {
    final gym = await repo.categories.add('Gimnasio', 'gimnasio', 0xFF26A69A);
    await repo.budgets.set(categoryId: gym, amount: 80000);
    expect(await repo.categories.remove(gym), isFalse);
    expect(await repo.categories.byId(gym), isNull);
    expect(await repo.budgets.all(), isEmpty);
  });

  test('consulta por mes trae solo ese mes, del más reciente al más antiguo', () async {
    final nequi = await repo.accounts.add('Nequi', 0);
    Future<void> ingreso(DateTime d) =>
        repo.movements.save(kind: MovementKind.income, amount: 1000, date: d, accountId: nequi, incomeKind: IncomeKind.extra);
    await ingreso(DateTime(2026, 11, 30, 23, 59));
    await ingreso(DateTime(2026, 12, 1));
    await ingreso(DateTime(2026, 12, 31, 23, 59));
    await ingreso(DateTime(2027, 1, 1));

    final dic = await repo.movements.between(DateTime(2026, 12), nextMonth(DateTime(2026, 12)));
    expect(dic.map((m) => m.date), [DateTime(2026, 12, 31, 23, 59), DateTime(2026, 12, 1)]);
  });

  test('saldo con ingresos, gastos y transferencias', () async {
    final nequi = await repo.accounts.add('Nequi', 100000);
    final efectivo = await repo.accounts.add('Efectivo', 0);
    final comida = await categoriaId('Alimentación');
    final hoy = DateTime(2026, 12, 25);

    await repo.movements.save(kind: MovementKind.income, amount: 2000000, date: hoy, accountId: nequi, incomeKind: IncomeKind.nomina);
    await repo.movements.save(
        kind: MovementKind.expense, amount: 3000, date: hoy, accountId: nequi, title: 'Tinto',
        categoryId: comida, expenseType: ExpenseType.hormiga);
    await repo.movements.save(kind: MovementKind.transfer, amount: 50000, date: hoy, accountId: nequi, toAccountId: efectivo);

    expect(await saldo(nequi), 100000 + 2000000 - 3000 - 50000);
    expect(await saldo(efectivo), 50000);

    final summary = MonthSummary.of(await db.select(db.movements).get());
    expect(summary.nomina, 2000000);
    expect(summary.hormiga, 3000);
    expect(summary.gastado, 3000); // la transferencia no cuenta como gasto
  });

  test('editar un gasto cambia monto y fecha sin duplicarlo', () async {
    final nequi = await repo.accounts.add('Nequi', 10000);
    final comida = await categoriaId('Alimentación');
    await repo.movements.save(
        kind: MovementKind.expense, amount: 3000, date: DateTime(2026, 12, 25), accountId: nequi, title: 'Tinto',
        categoryId: comida, expenseType: ExpenseType.hormiga);
    final original = await db.select(db.movements).getSingle();

    await repo.movements.save(
        id: original.id, kind: MovementKind.expense, amount: 4500, date: DateTime(2026, 12, 24), accountId: nequi,
        title: 'Tinto grande', categoryId: comida, expenseType: ExpenseType.hormiga);

    final editado = await db.select(db.movements).getSingle();
    expect(editado.amount, 4500);
    expect(editado.date, DateTime(2026, 12, 24));
    expect(await saldo(nequi), 5500);
  });

  test('borrar y deshacer restaura el saldo', () async {
    final nequi = await repo.accounts.add('Nequi', 10000);
    await repo.movements.save(kind: MovementKind.income, amount: 5000, date: DateTime.now(), accountId: nequi, incomeKind: IncomeKind.extra);
    final m = await db.select(db.movements).getSingle();

    final borrado = await repo.movements.delete(m.id);
    expect(await saldo(nequi), 10000);
    await repo.movements.restore(borrado!);
    expect(await saldo(nequi), 15000);
  });

  test('rechaza movimientos inválidos', () async {
    final nequi = await repo.accounts.add('Nequi', 0);
    final now = DateTime.now();
    expect(() => repo.movements.save(kind: MovementKind.income, amount: 0, date: now, accountId: nequi, incomeKind: IncomeKind.extra),
        throwsA(isA<ValidationException>()));
    expect(() => repo.movements.save(kind: MovementKind.expense, amount: 100, date: now, accountId: nequi), throwsA(isA<ValidationException>()));
    expect(() => repo.movements.save(kind: MovementKind.transfer, amount: 100, date: now, accountId: nequi, toAccountId: nequi),
        throwsA(isA<ValidationException>()));
  });

  test('cuentas y categorías usadas se archivan; sin uso se borran', () async {
    final vacia = await repo.accounts.add('Vacía', 0);
    final usada = await repo.accounts.add('Usada', 50000);
    final gym = await repo.categories.add('Gimnasio', 'gimnasio', 0xFF26A69A);
    final mascota = await repo.categories.add('Mascota', 'mascota', 0xFF8D6E63);
    await repo.movements.save(
        kind: MovementKind.expense, amount: 80000, date: DateTime.now(), accountId: usada,
        categoryId: gym, expenseType: ExpenseType.fijo, title: 'Mensualidad');

    expect(await repo.accounts.remove(vacia), isFalse);
    expect(await repo.accounts.remove(usada), isTrue);
    expect(await repo.categories.remove(mascota), isFalse);
    expect(await repo.categories.remove(gym), isTrue);

    expect(await (db.select(db.accounts)..where((a) => a.id.equals(vacia))).getSingleOrNull(), isNull);
    expect((await (db.select(db.accounts)..where((a) => a.id.equals(usada))).getSingle()).archived, isTrue);
    expect((await (db.select(db.categories)..where((c) => c.id.equals(gym))).getSingle()).archived, isTrue);
    expect(await db.select(db.movements).get(), hasLength(1)); // el historial se conserva
  });

  test('editar una categoría cambia nombre, ícono y color', () async {
    final id = await repo.categories.add('Gym', 'otro', 0xFF000000);
    await repo.categories.update(id, name: 'Gimnasio', icon: 'gimnasio', color: 0xFF26A69A);
    final c = await (db.select(db.categories)..where((c) => c.id.equals(id))).getSingle();
    expect((c.name, c.icon, c.color), ('Gimnasio', 'gimnasio', 0xFF26A69A));
  });
}
