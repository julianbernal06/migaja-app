// Prueba la base de datos real (Isar) con las mismas consultas que usa la app.
// La primera vez descarga el binario de Isar para el PC (isar.dll).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:gastos_hormiga/expense.dart';
import 'package:gastos_hormiga/expense_provider.dart';

void main() {
  late Isar isar;
  late FinanceRepository repo;

  setUpAll(() => Isar.initializeIsarCore(download: true));

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('gastos_test');
    isar = await Isar.open([AccountSchema, ExpenseSchema, IncomeSchema], directory: dir.path);
    repo = FinanceRepository(isar);
  });

  tearDown(() => isar.close(deleteFromDisk: true));

  test('las consultas que observan los providers funcionan', () async {
    final container = ProviderContainer(overrides: [isarProvider.overrideWithValue(isar)]);
    addTearDown(container.dispose);
    // listen (no read): en Riverpod 3 un provider sin oyentes queda pausado.
    container.listen(accountsProvider, (_, _) {});
    container.listen(expensesProvider, (_, _) {});
    container.listen(incomesProvider, (_, _) {});
    await expectLater(container.read(accountsProvider.future), completes);
    await expectLater(container.read(expensesProvider.future), completes);
    await expectLater(container.read(incomesProvider.future), completes);
  });

  test('flujo completo: cuenta, ingreso, gasto, borrar y deshacer', () async {
    await repo.addAccount('Nequi', 100000);
    final cuenta = (await isar.accounts.where().findFirst())!;

    await repo.addIncome(cuenta.id, 20000, note: 'Mesada');
    await repo.addExpense('Tinto', 3000, 'Alimentación', cuenta.id, ExpenseType.hormiga);

    Future<int> saldo() async => computeBalances(
          await isar.accounts.where().findAll(),
          await isar.expenses.where().findAll(),
          await isar.incomes.where().findAll(),
        )[cuenta.id]!;

    expect(await saldo(), 117000);

    final gasto = (await isar.expenses.where().findFirst())!;
    final borrado = await repo.deleteExpense(gasto.id);
    expect(await saldo(), 120000);

    await repo.restoreExpense(borrado!);
    expect(await saldo(), 117000);
  });

  test('cuenta sin movimientos se borra; con movimientos se archiva', () async {
    await repo.addAccount('Vacía', 0);
    await repo.addAccount('Usada', 50000);
    final vacia = (await isar.accounts.filter().nameEqualTo('Vacía').findFirst())!;
    final usada = (await isar.accounts.filter().nameEqualTo('Usada').findFirst())!;
    await repo.addExpense('Bus', 2950, 'Transporte', usada.id, ExpenseType.variable);

    await repo.removeAccount(vacia.id);
    await repo.removeAccount(usada.id);

    expect(await isar.accounts.get(vacia.id), isNull);
    expect((await isar.accounts.get(usada.id))!.archived, isTrue);
    expect(await isar.expenses.count(), 1); // el historial se conserva
  });
}
