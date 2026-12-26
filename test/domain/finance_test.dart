import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';

void main() {
  var id = 1;
  Movement mov(MovementKind kind, int amount, {int? cat}) => Movement(
        id: id++,
        kind: kind,
        amount: amount,
        date: DateTime(2026, 12, 10),
        title: '',
        accountId: 1,
        toAccountId: kind == MovementKind.transfer ? 2 : null,
        categoryId: cat,
        expenseType: kind == MovementKind.expense ? ExpenseType.variable : null,
        incomeKind: kind == MovementKind.income ? IncomeKind.extra : null,
      );

  test('agrupa los gastos por categoría, de mayor a menor', () {
    final r = spendingByCategory([
      mov(MovementKind.expense, 12000, cat: 1),
      mov(MovementKind.expense, 50000, cat: 2),
      mov(MovementKind.expense, 8000, cat: 1),
      mov(MovementKind.expense, 3000, cat: 3),
    ]);
    expect([for (final c in r) (c.categoryId, c.total)], [(2, 50000), (1, 20000), (3, 3000)]);
  });

  test('ingresos y transferencias no cuentan como gasto', () {
    final r = spendingByCategory([
      mov(MovementKind.income, 900000),
      mov(MovementKind.transfer, 100000),
      mov(MovementKind.expense, 5000, cat: 4),
    ]);
    expect([for (final c in r) (c.categoryId, c.total)], [(4, 5000)]);
  });

  test('sin gastos, lista vacía', () {
    expect(spendingByCategory([mov(MovementKind.income, 1000)]), isEmpty);
  });
}
