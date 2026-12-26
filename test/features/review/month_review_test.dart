import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/review/month_review.dart';

void main() {
  final nov = DateTime(2026, 11);
  var id = 1;
  const cats = {
    1: ExpenseCategory(id: 1, name: 'Comida fuera', icon: 'comida', color: 0, archived: false, fixed: false),
    2: ExpenseCategory(id: 2, name: 'Salidas', icon: 'ocio', color: 0, archived: false, fixed: false),
    3: ExpenseCategory(id: 3, name: 'Mascota', icon: 'mascota', color: 0, archived: false, fixed: false),
  };

  Movement gasto(int cat, int amount, {ExpenseType type = ExpenseType.variable, String title = 'x'}) => Movement(
        id: id++, kind: MovementKind.expense, amount: amount, date: DateTime(2026, 11, 10), title: title,
        accountId: 1, categoryId: cat, expenseType: type);

  MonthReview review(List<Movement> ms, List<Budget> budgets) =>
      reviewMonth(month: nov, movements: ms, budgets: budgets, categories: cats);

  const topeComida = Budget(id: 1, categoryId: 1, amount: 100000);
  const topeSalidas = Budget(id: 2, categoryId: 2, amount: 100000);
  const topeAntojos = Budget(id: 3, expenseType: ExpenseType.hormiga, amount: 50000);

  test('todo cumplido: mes de campeón y sin sugerencias', () {
    final r = review([gasto(1, 80000), gasto(2, 70000)], [topeComida, topeSalidas]);
    expect(r.headline, contains('campeón'));
    expect(r.suggestions, isEmpty);
  });

  test('pasado poquito: sugiere subir al gasto real', () {
    final r = review([gasto(1, 112000)], [topeComida]);
    final s = r.suggestions.single;
    expect(s.proposed, 115000);
    expect(s.reason, contains('12%'));
  });

  test('pasado mucho: solo sube 15%', () {
    final r = review([gasto(1, 180000)], [topeComida]);
    expect(r.suggestions.single.proposed, 115000);
    expect(r.suggestions.single.reason, contains('15%'));
  });

  test('sobrado: sugiere bajar y ahorrar la diferencia', () {
    final r = review([gasto(2, 20000)], [topeSalidas]);
    final s = r.suggestions.single;
    expect(s.proposed, 50000); // no baja de la mitad del tope
    expect(s.reason, contains('ahorro'));
  });

  test('antojos pasados: no se sube el tope y el titular lo dice', () {
    // 30k + 60k de antojos = 90k: dentro del tope de comida, fuera del de antojos
    final r = review([
      gasto(1, 30000),
      gasto(1, 30000, type: ExpenseType.hormiga, title: 'Tinto'),
      gasto(1, 30000, type: ExpenseType.hormiga, title: 'tinto '),
    ], [topeComida, topeAntojos]);
    final s = r.suggestions.firstWhere((s) => s.expenseType == ExpenseType.hormiga);
    expect(s.proposed, s.current);
    expect(r.headline, contains('hormigas'));
    // los antojos se agrupan por descripción sin importar mayúsculas/espacios
    expect(r.topAntojos.first.count, 2);
    expect(r.topAntojos.first.total, 60000);
  });

  test('categoría con gasto sin tope: sugiere crear uno', () {
    final r = review([gasto(1, 80000), gasto(3, 64000), gasto(3, 1000)], [topeComida]);
    final s = r.suggestions.single;
    expect(s.categoryId, 3);
    expect(s.current, isNull);
    expect(s.proposed, 65000);
    expect(r.unbudgeted['Mascota'], 65000);
  });

  test('gastos pequeños sin tope no generan sugerencia', () {
    expect(review([gasto(1, 80000), gasto(3, 15000)], [topeComida]).suggestions, isEmpty);
  });

  test('mes vacío', () {
    final r = review([], [topeComida]);
    expect(r.hasData, isFalse);
    expect(r.headline, contains('olvidó'));
  });

  test('pasarse poquito en total es "casi casi", aunque sea en el único tope', () {
    expect(review([gasto(1, 108000)], [topeComida]).headline, contains('Casi casi: te pasaste en 1 de 1 tope '));
  });

  test('pasarse en la mayoría de topes', () {
    final r = review([gasto(1, 150000), gasto(2, 150000)], [topeComida, topeSalidas]);
    expect(r.headline, contains('manos'));
  });
}
