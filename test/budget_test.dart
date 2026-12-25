import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/data/repository.dart';
import 'package:gastos_hormiga/roast/roast_service.dart';

void main() {
  late AppDatabase db;
  late FinanceRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = FinanceRepository(db);
  });
  tearDown(() => db.close());

  Future<int> cat(String name) async =>
      (await (db.select(db.categories)..where((c) => c.name.equals(name))).getSingle()).id;

  test('poner, cambiar y quitar un tope', () async {
    final comida = await cat('Alimentación');
    await repo.setBudget(categoryId: comida, amount: 200000);
    await repo.setBudget(categoryId: comida, amount: 250000);
    expect((await repo.budgets()).single.amount, 250000);

    await repo.setBudget(categoryId: comida, amount: 0);
    expect(await repo.budgets(), isEmpty);
  });

  test('tope por categoría y por tipo cuentan por separado', () async {
    final comida = await cat('Alimentación');
    final nequi = await repo.addAccount('Nequi', 0);
    await repo.setBudget(categoryId: comida, amount: 100000);
    await repo.setBudget(expenseType: ExpenseType.hormiga, amount: 50000);
    final dic = DateTime(2026, 12, 10);
    await repo.saveMovement(kind: MovementKind.expense, amount: 30000, date: dic, accountId: nequi,
        categoryId: comida, expenseType: ExpenseType.variable, title: 'Almuerzo');
    await repo.saveMovement(kind: MovementKind.expense, amount: 5000, date: dic, accountId: nequi,
        categoryId: comida, expenseType: ExpenseType.hormiga, title: 'Tinto');

    final cats = {for (final c in await db.select(db.categories).get()) c.id: c};
    final status = computeBudgetStatus(await repo.budgets(), await db.select(db.movements).get(), cats);
    expect(status.first.isTypeBudget, isTrue); // el de antojos va primero
    expect(status.first.spent, 5000);
    expect(status.last.spent, 35000);

    final o = BudgetOverview(status, DateTime(2026, 12), DateTime(2026, 12, 21));
    expect(o.limit, 100000); // el tope por tipo no se suma (se solapa)
    expect(o.remaining, 65000);
    expect(o.daysLeft, 11);
    expect(o.perDay, 65000 ~/ 11);
  });

  test('rechaza tope sin categoría ni tipo', () {
    expect(() => repo.setBudget(amount: 1000), throwsArgumentError);
  });

  test('el servicio de comentarios respeta el apagado y cuenta los del día', () async {
    final nequi = await repo.addAccount('Nequi', 0);
    final otro = await cat('Otro');
    final service = RoastService(repo, clock: () => DateTime(2026, 12, 15, 12));
    Future<int> antojo() => repo.saveMovement(kind: MovementKind.expense, amount: 3000, date: DateTime(2026, 12, 15, 12),
        accountId: nequi, categoryId: otro, expenseType: ExpenseType.hormiga, title: 'Tinto');

    expect(await service.afterSave(await antojo()), isNotNull);
    expect(await repo.setting(RoastKeys.today), '2026-12-15|1');

    await repo.setSetting(RoastKeys.enabled, '0');
    expect(await service.afterSave(await antojo()), isNull);
  });

  test('migración v1 → v2 conserva los datos', () async {
    final dir = await Directory.systemTemp.createTemp('gastos_migracion');
    final file = File('${dir.path}/db.sqlite');

    // Simula una base v1: sin tablas de presupuesto ni ajustes.
    final v1 = AppDatabase(NativeDatabase(file));
    await FinanceRepository(v1).addAccount('Nequi', 50000);
    await v1.customStatement('DROP TABLE budgets');
    await v1.customStatement('DROP TABLE settings');
    await v1.customStatement('PRAGMA user_version = 1');
    await v1.close();

    final v2 = AppDatabase(NativeDatabase(file));
    final repo2 = FinanceRepository(v2);
    expect((await v2.select(v2.accounts).get()).single.name, 'Nequi');
    await repo2.setBudget(expenseType: ExpenseType.hormiga, amount: 80000);
    await repo2.setSetting(RoastKeys.level, 'suave');
    expect((await repo2.budgets()).single.amount, 80000);
    await v2.close();
    await dir.delete(recursive: true);
  });
}
