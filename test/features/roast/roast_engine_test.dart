import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/roast/roast_engine.dart';
import 'package:gastos_hormiga/features/roast/roast_phrases.dart';

void main() {
  final now = DateTime(2026, 12, 15, 14, 0);
  var nextId = 1;

  // categoryId 2 = "Otro", la categoría por defecto de roast()
  Movement gasto(int amount, {String title = 'Algo', ExpenseType type = ExpenseType.variable, int categoryId = 2, DateTime? date}) =>
      Movement(
        id: nextId++,
        kind: MovementKind.expense,
        amount: amount,
        date: date ?? now,
        title: title,
        accountId: 1,
        categoryId: categoryId,
        expenseType: type,
      );

  const comida = ExpenseCategory(id: 1, name: 'Comida fuera', icon: 'comida', color: 0, archived: false, fixed: false);
  const otro = ExpenseCategory(id: 2, name: 'Otro', icon: 'otro', color: 0, archived: false, fixed: false);

  Roast? roast(
    Movement saved, {
    ExpenseCategory category = otro,
    List<Movement> month = const [],
    List<Budget> budgets = const [],
    List<Movement> recent = const [],
    RoastLevel level = RoastLevel.sarcastico,
    List<String> recentIds = const [],
    int shownToday = 0,
    DateTime? at,
    int? payday,
    int? salary,
    int? balance,
  }) =>
      pickRoast(
        RoastInput(
          saved: saved,
          category: category,
          monthMovements: [...month, saved],
          budgets: budgets,
          recentMovements: [...recent, saved],
          now: at ?? now,
          level: level,
          recentPhraseIds: recentIds,
          shownToday: shownToday,
          payday: payday,
          salary: salary,
          totalBalance: balance,
        ),
        random: Random(1),
      );

  test('un antojo recibe comentario de hormiga con sus datos', () {
    final r = roast(gasto(4500, title: 'Tinto', type: ExpenseType.hormiga));
    expect(r, isNotNull);
    expect(r!.phrase.trigger, RoastTrigger.hormiga);
    expect(r.text, isNot(contains('{'))); // sin marcadores sin llenar
  });

  test('un gasto normal sin nada especial no se comenta', () {
    expect(roast(gasto(50000, title: 'Matrícula')), isNull);
  });

  test('detecta comida fuera por la categoría o el texto', () {
    expect(roast(gasto(18900, title: 'Combo Ara'))!.phrase.trigger, RoastTrigger.eatingOut);
    expect(roast(gasto(18900, title: 'Almuerzo'), category: comida)!.phrase.trigger, RoastTrigger.eatingOut);
  });

  test('detecta compras online', () {
    expect(roast(gasto(60000, title: 'Pedido Temu'))!.phrase.trigger, RoastTrigger.online);
  });

  test('domicilio de noche tiene prioridad', () {
    final noche = DateTime(2026, 12, 15, 23, 40);
    final r = roast(gasto(25000, title: 'Domicilio pizza', date: noche), at: noche);
    expect(r!.phrase.trigger, RoastTrigger.lateNightDelivery);
    expect(r.text, contains('11:40 p. m.'));
  });

  test('un gasto de noche que no es domicilio no habla de domicilios', () {
    final noche = DateTime(2026, 12, 15, 23, 40);
    for (var i = 0; i < 10; i++) {
      final r = roast(gasto(12500, title: 'Almuerzo corrientazo', date: noche), at: noche);
      expect(r!.phrase.trigger, RoastTrigger.lateNight);
      expect(r.text.toLowerCase(), isNot(contains('domicili')));
    }
  });

  test('el tope de una categoría fija no se comenta al llegar al 80% ni al pasarse', () {
    const arriendo = ExpenseCategory(id: 2, name: 'Arriendo', icon: 'casa', color: 0, archived: false, fixed: true);
    const tope = Budget(id: 9, categoryId: 2, amount: 100000);
    // pagar el arriendo completo de una vez: 0% → 100%
    expect(roast(gasto(100000, title: 'Arriendo'), category: arriendo, budgets: [tope]), isNull);
    expect(roast(gasto(20000, title: 'Arriendo'), category: arriendo, month: [gasto(90000)], budgets: [tope]), isNull);
  });

  test('tres antojos en el día', () {
    final antes = [gasto(3000, type: ExpenseType.hormiga), gasto(2000, type: ExpenseType.hormiga)];
    final r = roast(gasto(2500, type: ExpenseType.hormiga), month: antes);
    expect(r!.phrase.trigger, RoastTrigger.manyToday);
    expect(r.text, contains('3'));
  });

  group('presupuesto', () {
    const tope = Budget(id: 1, categoryId: 2, amount: 100000);

    test('avisa al cruzar el 80%', () {
      final r = roast(gasto(10000), month: [gasto(75000)], budgets: [tope]);
      expect(r!.phrase.trigger, RoastTrigger.budget80);
      expect(r.text, contains('85%'));
    });

    test('avisa al pasarse, una sola vez', () {
      expect(roast(gasto(20000), month: [gasto(90000)], budgets: [tope])!.phrase.trigger, RoastTrigger.budgetExceeded);
      // ya estaba pasado: no repite el aviso
      expect(roast(gasto(5000), month: [gasto(120000)], budgets: [tope]), isNull);
    });

    test('tope de antojos por tipo', () {
      const topeHormiga = Budget(id: 2, expenseType: ExpenseType.hormiga, amount: 10000);
      final r = roast(gasto(3000, type: ExpenseType.hormiga, categoryId: 2),
          month: [gasto(8000, type: ExpenseType.hormiga, categoryId: 2, date: DateTime(2026, 12, 1))],
          budgets: [topeHormiga]);
      expect(r!.phrase.trigger, RoastTrigger.budgetExceeded);
      expect(r.text, contains('antojos'));
    });

    test('los avisos de presupuesto pasan aunque se llegue al tope diario', () {
      expect(roast(gasto(3000, type: ExpenseType.hormiga), shownToday: roastDailyCap), isNull);
      expect(roast(gasto(20000), month: [gasto(90000)], budgets: [tope], shownToday: roastDailyCap), isNotNull);
    });
  });

  group('día de pago', () {
    test('cuenta los días, también al pasar de mes y en meses cortos', () {
      expect(daysUntilPayday(30, DateTime(2026, 12, 25)), 5);
      expect(daysUntilPayday(15, DateTime(2026, 12, 25)), 21); // 15 de enero
      expect(daysUntilPayday(31, DateTime(2026, 11, 28)), 2); // noviembre tiene 30
      expect(daysUntilPayday(30, DateTime(2026, 12, 30)), 0);
      expect(daysUntilPayday(null, DateTime(2026, 12, 30)), isNull);
    });

    test('avisa si faltan pocos días y queda poca plata', () {
      // día 15, pago el 20 (faltan 5), nómina 2M → umbral 300k
      final r = roast(gasto(30000, title: 'Ropa'), payday: 20, salary: 2000000, balance: 120000);
      expect(r!.phrase.trigger, RoastTrigger.nearPayday);
      expect(r.text, allOf(contains('5'), contains('\$120.000')));
    });

    test('no avisa si hay plata suficiente o falta mucho', () {
      expect(roast(gasto(30000, title: 'Ropa'), payday: 20, salary: 2000000, balance: 900000), isNull);
      expect(roast(gasto(30000, title: 'Ropa'), payday: 30, salary: 2000000, balance: 50000), isNull);
    });
  });

  test('celebra una racha de 3+ días sin antojos', () {
    final viejo = gasto(3000, type: ExpenseType.hormiga, date: DateTime(2026, 12, 10));
    final r = roast(gasto(80000, title: 'Mercado'), recent: [viejo]);
    expect(r!.phrase.trigger, RoastTrigger.goodStreak);
    expect(r.text, contains('5'));
  });

  test('respeta el nivel de picante', () {
    for (var i = 0; i < 20; i++) {
      final r = roast(gasto(3000, type: ExpenseType.hormiga), level: RoastLevel.suave);
      expect(r!.phrase.level, RoastLevel.suave);
    }
  });

  test('no repite frases recientes', () {
    final suaves = roastPhrases.where((p) => p.trigger == RoastTrigger.hormiga && p.level == RoastLevel.suave).toList();
    final r = roast(gasto(3000, type: ExpenseType.hormiga), level: RoastLevel.suave, recentIds: [suaves.first.id]);
    expect(r!.phrase.id, isNot(suaves.first.id));
  });

  test('ingresos y transferencias nunca se comentan', () {
    final ingreso = Movement(id: 99, kind: MovementKind.income, amount: 100, date: now, title: '', accountId: 1, incomeKind: IncomeKind.extra);
    expect(pickRoast(RoastInput(saved: ingreso, category: null, monthMovements: [ingreso], budgets: [], recentMovements: [], now: now)), isNull);
  });

  test('todas las frases usan marcadores conocidos', () {
    const conocidos = {'titulo', 'monto', 'categoria', 'n', 'hora', 'proyeccion', 'pct', 'dia', 'dias', 'faltan', 'saldo'};
    for (final p in roastPhrases) {
      for (final m in RegExp(r'\{(\w+)\}').allMatches(p.text)) {
        expect(conocidos, contains(m[1]), reason: 'Frase ${p.id}');
      }
    }
    expect(roastPhrases.map((p) => p.id).toSet().length, roastPhrases.length, reason: 'ids repetidos');
  });
}
