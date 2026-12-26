// La gráfica del dashboard muestra los gastos del mes por categoría.
import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/app/app.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/data/app_repositories.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/wizard/profile_prefs.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('lista todas las categorías con gasto, de mayor a menor, con su porcentaje', (tester) async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = AppRepositories(db);
    await tester.runAsync(() async {
      final nequi = await repo.accounts.add('Nequi', 1000000);
      Future<void> gasto(String categoria, int monto) async {
        final cat = (await repo.categories.byName(categoria))!.id;
        await repo.movements.save(kind: MovementKind.expense, amount: monto, date: DateTime(2026, 12, 10),
            accountId: nequi, categoryId: cat, expenseType: ExpenseType.variable, title: categoria);
      }

      await gasto('Ocio', 85000);
      await gasto('Transporte', 45000);
      await gasto('Alimentación', 20000);
      await gasto('Ocio', 15000); // se suma a Ocio: 100.000
      await gasto('Otro', 600); // muy pequeño: "<1%"
      // Un ingreso no debe aparecer en la gráfica
      await repo.movements.save(kind: MovementKind.income, amount: 2000000, date: DateTime(2026, 12, 1),
          accountId: nequi, incomeKind: IncomeKind.nomina);
      await ProfilePrefs.skipWizard(repo.settings);
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), clockProvider.overrideWithValue(() => DateTime(2026, 12, 15))],
      child: const GastosHormigaApp(),
    ));
    await _settle(tester);

    final lista = find.descendant(of: find.byKey(const Key('dashboard-list')), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Gastos por categoría'), 300, scrollable: lista);
    await tester.scrollUntilVisible(find.text('<1%'), 200, scrollable: lista);

    // Total en el centro de la dona (sin el ingreso). También sale en la
    // tarjeta "Gastado", así que se busca junto a la palabra "gastado".
    final centro = find.ancestor(of: find.text('gastado'), matching: find.byType(Column)).first;
    expect(find.descendant(of: centro, matching: find.text('\$165.600')), findsOneWidget);
    // Orden de mayor a menor y porcentajes
    final ocio = tester.getTopLeft(find.text('Ocio').last).dy;
    final transporte = tester.getTopLeft(find.text('Transporte').last).dy;
    final alimentacion = tester.getTopLeft(find.text('Alimentación').last).dy;
    expect(ocio < transporte && transporte < alimentacion, isTrue);
    expect(find.text('60%'), findsOneWidget); // 100.000 / 165.600
    expect(find.text('27%'), findsOneWidget); // 45.000
    expect(find.text('12%'), findsOneWidget); // 20.000
    expect(find.text('<1%'), findsOneWidget); // 600

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}
