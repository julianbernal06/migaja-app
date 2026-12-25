// Prueba de interfaz: maneja la app tocando botones, como lo haría el usuario.
import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/main.dart';
import 'package:gastos_hormiga/providers.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('crear cuenta, registrar gasto y ver el saldo', (tester) async {
    // closeStreamsSynchronously: evita timers pendientes al terminar el test.
    final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MyApp(),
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
    await tester.tap(find.text('Guardar'));
    await _settle(tester, 'gasto guardado');

    expect(find.text('Tinto'), findsOneWidget);
    expect(find.text('-\$3.500'), findsOneWidget);
    expect(find.text('\$96.500'), findsOneWidget); // saldo total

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
