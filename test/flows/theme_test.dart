// Recorre las pantallas en tema oscuro y prueba el selector de apariencia.
// Cualquier desborde o error de dibujo hace fallar el test.
import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/app/app.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/data/app_repositories.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/appearance/appearance.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<AppDatabase> abrir(WidgetTester tester, {ThemeMode? modo}) async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repos = AppRepositories(db);
    await tester.runAsync(() async {
      final nequi = await repos.accounts.add('Nequi', 250000);
      final ocio = (await repos.categories.byName('Ocio'))!.id;
      await repos.budgets.set(categoryId: ocio, amount: 100000);
      await repos.budgets.set(expenseType: ExpenseType.hormiga, amount: 50000);
      await repos.movements.save(kind: MovementKind.expense, amount: 85000, date: DateTime(2026, 12, 10), accountId: nequi,
          categoryId: ocio, expenseType: ExpenseType.hormiga, title: 'Cine y crispetas');
      await repos.movements.save(kind: MovementKind.income, amount: 2750000, date: DateTime(2026, 12, 1), accountId: nequi,
          incomeKind: IncomeKind.nomina);
      if (modo != null) await AppearancePrefs.setThemeMode(repos.settings, modo);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), clockProvider.overrideWithValue(() => DateTime(2026, 12, 15))],
      child: const GastosHormigaApp(),
    ));
    await _settle(tester);
    return db;
  }

  Future<void> cerrar(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }

  Brightness brillo(WidgetTester tester) => Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

  testWidgets('todas las pantallas principales se dibujan bien en oscuro', (tester) async {
    final db = await abrir(tester, modo: ThemeMode.dark);
    expect(brillo(tester), Brightness.dark);
    expect(find.text('Saldo Total Disponible'), findsOneWidget);

    // Hoja de cuentas
    await tester.tap(find.byTooltip('Cuentas'));
    await _settle(tester);
    expect(find.text('Mis Cuentas'), findsOneWidget);
    await tester.binding.handlePopRoute(); // botón "atrás": cierra la hoja
    await _settle(tester);

    // Formulario de gasto
    await tester.tap(find.byTooltip('Registrar movimiento'));
    await _settle(tester);
    expect(find.text('Registrar gasto'), findsOneWidget);
    await tester.binding.handlePopRoute(); // botón "atrás": cierra la hoja
    await _settle(tester);

    // Presupuesto
    // Se entra desde el menú: la tarjeta puede quedar detrás del botón flotante.
    await tester.tap(find.byTooltip('Más opciones'));
    await _settle(tester);
    await tester.tap(find.text('Presupuesto').last);
    await _settle(tester);
    expect(find.text('Presupuesto de Diciembre'), findsOneWidget);
    await tester.tap(find.byTooltip('Atrás'));
    await _settle(tester);

    // Asistente hasta la revisión del plan
    await tester.tap(find.byTooltip('Más opciones'));
    await _settle(tester);
    await tester.tap(find.text('Armar presupuesto'));
    await _settle(tester);
    await tester.tap(find.text('Empezar'));
    await _settle(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Nómina neta mensual'), '2750000');
    // Ya hay cuenta: el asistente se salta ese paso (ingresos → prioridad = 7 "Siguiente").
    for (var i = 0; i < 7; i++) {
      await tester.tap(find.text('Siguiente'));
      await _settle(tester);
    }
    expect(find.text('Ver mi plan'), findsOneWidget);
    await tester.tap(find.text('Ver mi plan'));
    await _settle(tester);
    expect(find.text('Tu plan'), findsOneWidget);

    await cerrar(tester, db);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('el selector de apariencia cambia el tema', (tester) async {
    final db = await abrir(tester, modo: ThemeMode.light);
    expect(brillo(tester), Brightness.light);

    await tester.tap(find.byTooltip('Más opciones'));
    await _settle(tester);
    await tester.tap(find.text('Apariencia'));
    await _settle(tester);
    await tester.tap(find.text('Oscuro'));
    await _settle(tester);
    expect(brillo(tester), Brightness.dark);

    await tester.tap(find.text('Claro'));
    await _settle(tester);
    expect(brillo(tester), Brightness.light);

    await cerrar(tester, db);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

/// Drift trabaja fuera del reloj falso de los tests: se le da tiempo real.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}
