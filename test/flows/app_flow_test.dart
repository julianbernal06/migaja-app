// Prueba de interfaz: maneja la app tocando botones, como lo haría el usuario.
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

  testWidgets('crear cuenta, registrar gasto y ver el saldo', (tester) async {
    // closeStreamsSynchronously: evita timers pendientes al terminar el test.
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    // Pantalla de celular (360×800) en vez de la de 800×600 por defecto.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const GastosHormigaApp(),
    ));
    await _settle(tester, 'inicio');
    expect(find.text('Sin movimientos este mes'), findsOneWidget);

    // Crear cuenta desde la hoja de cuentas
    await tester.tap(find.byTooltip('Cuentas'));
    await _settle(tester, 'hoja cuentas');
    await tester.tap(find.text('Crear Nueva Cuenta'));
    await _settle(tester, 'diálogo cuenta');
    await tester.enterText(find.widgetWithText(TextField, 'Nombre (ej. Nequi)'), 'Nequi');
    await tester.enterText(find.widgetWithText(TextField, 'Saldo inicial'), '100000');
    await tester.tap(find.text('Crear'));
    await _settle(tester, 'cuenta creada');
    expect(find.text('Saldo: \$100.000'), findsOneWidget);

    // Cerrar la hoja y registrar un gasto hormiga
    await tester.tapAt(const Offset(10, 10));
    await _settle(tester, 'hoja cerrada');
    await tester.tap(find.byTooltip('Registrar movimiento'));
    await _settle(tester, 'formulario');
    await tester.enterText(find.widgetWithText(TextField, 'Monto'), '3500');
    await tester.enterText(find.widgetWithText(TextField, 'Descripción'), 'Tinto');
    // Ya no viene marcado como antojo por defecto: hay que marcar la casilla.
    await tester.tap(find.text('☕ Es un antojo (gasto hormiga)'));
    await _settle(tester, 'tipo hormiga');
    await tester.tap(find.text('Guardar'));
    await _settle(tester, 'gasto guardado');

    // Un antojo recibe comentario gracioso
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close)); // cerrar el comentario
    await _settle(tester, 'comentario cerrado');

    // El historial queda abajo: desplazarse hasta el gasto
    final lista = find.descendant(of: find.byKey(const Key('dashboard-list')), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Tinto'), 200, scrollable: lista);
    expect(find.text('Tinto'), findsOneWidget);
    expect(find.text('-\$3.500'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('\$96.500'), -200, scrollable: lista);
    expect(find.text('\$96.500'), findsOneWidget); // saldo total
    await tester.scrollUntilVisible(find.text('Ahora no'), 200, scrollable: lista);

    // Posponer el asistente: queda la tarjeta para poner topes a mano
    await tester.tap(find.text('Ahora no'));
    await _settle(tester, 'asistente pospuesto');

    // Poner tope de antojos desde la pantalla de presupuesto
    await tester.tap(find.text('Ponle topes a tu mes'));
    await _settle(tester, 'presupuesto');
    await tester.tap(find.text('Gastos hormiga'));
    await _settle(tester, 'diálogo tope');
    await tester.enterText(find.byType(TextField), '10000');
    await tester.tap(find.text('Guardar'));
    await _settle(tester, 'tope guardado');
    expect(find.text('\$3.500 / \$10.000'), findsOneWidget);
    expect(find.text('Quedan \$6.500'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(seconds: 60)));

  wizardFlow();
  reviewFlow();
  suggestionsFlow();
  availableFlow();
  fixedCategoryFlow();
}

void reviewFlow() {
  testWidgets('cierre de mes: tarjeta, sugerencias y aplicar ajustes', (tester) async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // Mes anterior: tope de Ocio $100.000 y se gastaron $110.000 (10% de más)
    final repo = AppRepositories(db);
    final hoy = DateTime(2026, 12, 15); // "hoy" fijo con el reloj inyectable
    final anterior = DateTime(2026, 11, 10);
    final ocio = await tester.runAsync(() async {
      final cuenta = await repo.accounts.add('Nequi', 500000);
      final ocio = (await repo.categories.byName('Ocio'))!.id;
      await repo.budgets.set(categoryId: ocio, amount: 100000);
      await repo.movements.save(kind: MovementKind.expense, amount: 110000, date: anterior, accountId: cuenta,
          categoryId: ocio, expenseType: ExpenseType.variable, title: 'Concierto');
      await ProfilePrefs.skipWizard(repo.settings);
      return ocio;
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), clockProvider.overrideWithValue(() => hoy)],
      child: const GastosHormigaApp(),
    ));
    await _settle(tester, 'inicio');
    expect(find.text('¿Cómo te fue en Noviembre?'), findsOneWidget);
    final tarjeta = find.textContaining('¿Cómo te fue en');
    expect(tarjeta, findsOneWidget);

    await tester.tap(tarjeta);
    await _settle(tester, 'cierre');
    expect(find.textContaining('Casi casi'), findsOneWidget);
    expect(find.text('Ocio: \$100.000 → \$110.000'), findsOneWidget);

    await tester.tap(find.text('Aplicar 1 ajustes'));
    await _settle(tester, 'ajustes aplicados');
    expect(find.textContaining('¿Cómo te fue en'), findsNothing); // ya se vio

    final budgets = await tester.runAsync(repo.budgets.all);
    expect(budgets!.singleWhere((b) => b.categoryId == ocio).amount, 110000);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

void wizardFlow() {
  testWidgets('asistente: de la bienvenida a un presupuesto aplicado', (tester) async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(overrides: [databaseProvider.overrideWithValue(db)], child: const GastosHormigaApp()));
    await _settle(tester, 'inicio');
    expect(find.text('✨ Arma tu presupuesto en 2 minutos'), findsOneWidget);

    await tester.tap(find.text('Empezar'));
    await _settle(tester, 'asistente');
    await tester.tap(find.text('Empezar')); // pantalla de introducción
    await _settle(tester, 'ingresos');

    // Sin nómina no deja avanzar
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'validación');
    expect(find.text('Escribe cuánto te llega al mes'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Nómina neta mensual'), '2750000');
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'vivienda');
    await tester.enterText(find.widgetWithText(TextFormField, 'Lo que aportas en la casa'), '900000');
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'estudio');
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'transporte');
    await tester.tap(find.text('Moto propia'));
    await _settle(tester, 'moto');
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'otros fijos');
    await tester.enterText(find.widgetWithText(TextFormField, 'Cuotas de deudas al mes'), '500000');
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'colchón');
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'fugas');
    await tester.tap(find.text('☕ Antojos diarios'));
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'prioridad');
    await tester.tap(find.text('Siguiente'));
    await _settle(tester, 'cuenta');
    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre (ej. Nequi, Bancolombia)'), 'Nequi');
    await tester.tap(find.text('Ver mi plan'));
    await _settle(tester, 'plan');

    expect(find.text('Nómina: \$2.750.000'), findsOneWidget);
    expect(find.text('Aporte a la casa'), findsOneWidget);
    expect(find.text('Apartado moto · apartar'), findsOneWidget);

    final aplicar = find.text('Aplicar presupuesto');
    await tester.scrollUntilVisible(aplicar, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(aplicar);
    await _settle(tester, 'aplicado');

    // De vuelta en el dashboard: hay presupuesto, cuenta y ya no sale la bienvenida
    expect(find.text('✨ Arma tu presupuesto en 2 minutos'), findsNothing);
    expect(find.text('Presupuesto'), findsOneWidget);
    expect(find.text('Antojos'), findsOneWidget);
    expect(find.textContaining('Nequi'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

/// Drift trabaja fuera del reloj falso de los tests: se le da tiempo real y
/// luego se avanzan cuadros. No se usa pumpAndSettle porque una animación
/// infinita (el círculo de "cargando") lo dejaría esperando para siempre.
Future<void> _settle(WidgetTester tester, String paso) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  debugPrint('✓ $paso');
}

/// El formulario sugiere la última categoría y el tipo usado en ella.
void suggestionsFlow() {
  testWidgets('el formulario recuerda la última categoría y su tipo', (tester) async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = AppRepositories(db);
    final ocio = await tester.runAsync(() async {
      final nequi = await repo.accounts.add('Nequi', 100000);
      final ocio = (await repo.categories.byName('Ocio'))!.id;
      // Último gasto: Ocio, marcado como hormiga.
      await repo.movements.save(kind: MovementKind.expense, amount: 5000, date: DateTime(2026, 12, 10), accountId: nequi,
          categoryId: ocio, expenseType: ExpenseType.hormiga, title: 'Chicle');
      await ProfilePrefs.skipWizard(repo.settings);
      return ocio;
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), clockProvider.overrideWithValue(() => DateTime(2026, 12, 15))],
      child: const GastosHormigaApp(),
    ));
    await _settle(tester, 'inicio');
    await tester.tap(find.byTooltip('Registrar movimiento'));
    await _settle(tester, 'formulario');
    await tester.enterText(find.widgetWithText(TextField, 'Monto'), '3000');
    await tester.enterText(find.widgetWithText(TextField, 'Descripción'), 'Mecato');
    await tester.tap(find.text('Guardar'));
    await _settle(tester, 'guardado sin tocar categoría ni tipo');

    final ultimo = await tester.runAsync(repo.movements.lastExpense);
    expect(ultimo!.title, 'Mecato');
    expect(ultimo.categoryId, ocio); // la última usada, no la primera alfabética
    expect(ultimo.expenseType, ExpenseType.hormiga); // el tipo que tuvo en esa categoría

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

/// Lo apartado se muestra aparte y no suma al disponible.
void availableFlow() {
  testWidgets('el saldo disponible no incluye las cuentas de apartado', (tester) async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = AppRepositories(db);
    await tester.runAsync(() async {
      await repo.accounts.add('Nequi', 300000);
      await repo.accounts.add('Universidad', 420000, reserved: true);
      await ProfilePrefs.skipWizard(repo.settings);
    });

    await tester.pumpWidget(ProviderScope(overrides: [databaseProvider.overrideWithValue(db)], child: const GastosHormigaApp()));
    await _settle(tester, 'inicio');
    expect(find.text('\$300.000'), findsOneWidget); // disponible
    expect(find.text('Apartado: \$420.000'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

/// Con una categoría fija no se pregunta si es antojo: el gasto queda fijo.
void fixedCategoryFlow() {
  testWidgets('una categoría fija oculta la casilla de antojo y guarda el gasto como fijo', (tester) async {
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = AppRepositories(db);
    await tester.runAsync(() async {
      final nequi = await repo.accounts.add('Nequi', 2000000);
      // El último gasto fue en "Arriendo" (fija de fábrica): el formulario la sugiere.
      final arriendo = (await repo.categories.byName('Arriendo'))!.id;
      await repo.movements.save(kind: MovementKind.expense, amount: 900000, date: DateTime(2026, 11, 1), accountId: nequi,
          categoryId: arriendo, expenseType: ExpenseType.fijo, title: 'Arriendo noviembre');
      await ProfilePrefs.skipWizard(repo.settings);
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), clockProvider.overrideWithValue(() => DateTime(2026, 12, 1))],
      child: const GastosHormigaApp(),
    ));
    await _settle(tester, 'inicio');
    await tester.tap(find.byTooltip('Registrar movimiento'));
    await _settle(tester, 'formulario');
    expect(find.text('☕ Es un antojo (gasto hormiga)'), findsNothing);
    expect(find.text('Gasto fijo: se paga cada mes.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Monto'), '900000');
    await tester.enterText(find.widgetWithText(TextField, 'Descripción'), 'Arriendo diciembre');
    await tester.tap(find.text('Guardar'));
    await _settle(tester, 'guardado');
    final ultimo = await tester.runAsync(repo.movements.lastExpense);
    expect((ultimo!.title, ultimo.expenseType), ('Arriendo diciembre', ExpenseType.fijo));

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(seconds: 60)));
}
