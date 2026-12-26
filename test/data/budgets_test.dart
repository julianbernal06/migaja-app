
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/core/errors.dart';
import 'package:gastos_hormiga/data/app_repositories.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/features/roast/roast_prefs.dart';
import 'package:gastos_hormiga/features/roast/roast_service.dart';

void main() {
  late AppDatabase db;
  late AppRepositories repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = AppRepositories(db);
  });
  tearDown(() => db.close());

  Future<int> cat(String name) async =>
      (await (db.select(db.categories)..where((c) => c.name.equals(name))).getSingle()).id;

  test('poner, cambiar y quitar un tope', () async {
    final comida = await cat('Alimentación');
    await repo.budgets.set(categoryId: comida, amount: 200000);
    await repo.budgets.set(categoryId: comida, amount: 250000);
    expect((await repo.budgets.all()).single.amount, 250000);

    await repo.budgets.set(categoryId: comida, amount: 0);
    expect(await repo.budgets.all(), isEmpty);
  });

  test('tope por categoría y por tipo cuentan por separado', () async {
    final comida = await cat('Alimentación');
    final nequi = await repo.accounts.add('Nequi', 0);
    await repo.budgets.set(categoryId: comida, amount: 100000);
    await repo.budgets.set(expenseType: ExpenseType.hormiga, amount: 50000);
    final dic = DateTime(2026, 12, 10);
    await repo.movements.save(kind: MovementKind.expense, amount: 30000, date: dic, accountId: nequi,
        categoryId: comida, expenseType: ExpenseType.variable, title: 'Almuerzo');
    await repo.movements.save(kind: MovementKind.expense, amount: 5000, date: dic, accountId: nequi,
        categoryId: comida, expenseType: ExpenseType.hormiga, title: 'Tinto');

    final cats = {for (final c in await db.select(db.categories).get()) c.id: c};
    final status = computeBudgetStatus(await repo.budgets.all(), await db.select(db.movements).get(), cats);
    expect(status.first.isTypeBudget, isTrue); // el de antojos va primero
    expect(status.first.spent, 5000);
    expect(status.last.spent, 35000);

    final o = BudgetOverview(status, DateTime(2026, 12), DateTime(2026, 12, 21));
    expect(o.limit, 100000); // el tope por tipo no se suma (se solapa)
    expect(o.remaining, 65000);
    expect(o.daysLeft, 11);
    expect(o.perDay, 65000 ~/ 11);
  });

  test('el "al día" sale solo de los topes flexibles; los fijos van aparte', () async {
    final comida = await cat('Alimentación');
    final casa = await cat('Arriendo');
    final nequi = await repo.accounts.add('Nequi', 0);
    await repo.budgets.set(categoryId: comida, amount: 300000);
    await repo.budgets.set(categoryId: casa, amount: 900000); // "Arriendo" es fija de fábrica
    final dic = DateTime(2026, 12, 10);
    await repo.movements.save(kind: MovementKind.expense, amount: 60000, date: dic, accountId: nequi,
        categoryId: comida, expenseType: ExpenseType.variable, title: 'Mercado');
    await repo.movements.save(kind: MovementKind.expense, amount: 900000, date: dic, accountId: nequi,
        categoryId: casa, expenseType: ExpenseType.fijo, title: 'Aporte');

    final cats = {for (final c in await db.select(db.categories).get()) c.id: c};
    final status = computeBudgetStatus(await repo.budgets.all(), await db.select(db.movements).get(), cats);
    final o = BudgetOverview(status, DateTime(2026, 12), DateTime(2026, 12, 21));
    expect((o.limit, o.spent), (300000, 60000)); // solo flexibles
    expect((o.fixedLimit, o.fixedSpent, o.fixedPending), (900000, 900000, 0));
    expect(o.perDay, 240000 ~/ 11); // sin contar el aporte
  });

  test('lo fijo es de la categoría: viene de fábrica y se puede cambiar', () async {
    expect((await repo.categories.byName('Arriendo'))!.fixed, isTrue);
    expect((await repo.categories.byName('Ocio'))!.fixed, isFalse);
    final gym = await repo.categories.add('Gimnasio', 'gimnasio', 0, fixed: true);
    expect((await repo.categories.byId(gym))!.fixed, isTrue);
    await repo.categories.setFixed(gym, false);
    expect((await repo.categories.byId(gym))!.fixed, isFalse);
    // renombrar sin decir nada de "fijo" lo conserva
    await repo.categories.setFixed(gym, true);
    await repo.categories.update(gym, name: 'Gym', icon: 'gimnasio', color: 0);
    expect((await repo.categories.byId(gym))!.fixed, isTrue);
  });

  test('el aviso de día de pago no cuenta la plata apartada', () async {
    final nequi = await repo.accounts.add('Nequi', 100000);
    await repo.accounts.add('Universidad', 2000000, reserved: true);
    final otro = await cat('Otro');
    await repo.settings.set('profile', '{"salary":2000000,"payday":20}');
    final service = RoastService(repo, clock: () => DateTime(2026, 12, 15, 12));
    final id = await repo.movements.save(kind: MovementKind.expense, amount: 30000, date: DateTime(2026, 12, 15, 12),
        accountId: nequi, categoryId: otro, expenseType: ExpenseType.variable, title: 'Ropa');
    // disponible = 70.000 (< 15% de 2M) aunque en total haya 2.070.000
    expect(await service.afterSave(id), contains('\$70.000'));
  });

  test('rechaza tope sin categoría ni tipo', () {
    expect(() => repo.budgets.set(amount: 1000), throwsA(isA<ValidationException>()));
  });

  test('el servicio de comentarios respeta el apagado y cuenta los del día', () async {
    final nequi = await repo.accounts.add('Nequi', 0);
    final otro = await cat('Otro');
    final service = RoastService(repo, clock: () => DateTime(2026, 12, 15, 12));
    Future<int> antojo() => repo.movements.save(kind: MovementKind.expense, amount: 3000, date: DateTime(2026, 12, 15, 12),
        accountId: nequi, categoryId: otro, expenseType: ExpenseType.hormiga, title: 'Tinto');

    expect(await service.afterSave(await antojo()), isNotNull);
    expect(RoastPrefs.fromSettings(await repo.settings.all()).shownOn(DateTime(2026, 12, 15)), 1);

    await RoastPrefs.setEnabled(repo.settings, false);
    expect(await service.afterSave(await antojo()), isNull);
  });
}
