import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/core/errors.dart';
import 'package:gastos_hormiga/shared/guard.dart';

void main() {
  Future<ScaffoldMessengerState> messenger(WidgetTester tester) async {
    final key = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(MaterialApp(scaffoldMessengerKey: key, home: const Scaffold()));
    return key.currentState!;
  }

  testWidgets('devuelve el resultado si todo sale bien', (tester) async {
    final m = await messenger(tester);
    expect(await guard(m, () async => 42), 42);
    expect(await guardOk(m, () async {}), isTrue);
  });

  testWidgets('un error de validación muestra su mensaje', (tester) async {
    final m = await messenger(tester);
    final ok = await guardOk(m, () async => throw const ValidationException('El monto debe ser mayor que \$0'));
    await tester.pump();
    expect(ok, isFalse);
    expect(find.text('El monto debe ser mayor que \$0'), findsOneWidget);
  });

  testWidgets('un error inesperado muestra un mensaje genérico', (tester) async {
    final m = await messenger(tester);
    final result = await guard<int>(m, () async => throw StateError('base de datos cerrada'));
    await tester.pump();
    expect(result, isNull);
    expect(find.text('Algo salió mal. Intenta de nuevo.'), findsOneWidget);
    expect(find.textContaining('base de datos'), findsNothing); // no se filtran detalles técnicos
  });
}
