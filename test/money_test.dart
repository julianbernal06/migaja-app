import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/expense.dart';
import 'package:gastos_hormiga/expense_provider.dart';
import 'package:gastos_hormiga/money.dart';

void main() {
  group('parseCop', () {
    test('entiende el punto de miles colombiano', () {
      expect(parseCop('15.000'), 15000);
      expect(parseCop('\$1.250.000'), 1250000);
      expect(parseCop('15000'), 15000);
      expect(parseCop('15 000'), 15000);
    });

    test('devuelve null si no hay dígitos', () {
      expect(parseCop(''), isNull);
      expect(parseCop('abc'), isNull);
    });
  });

  group('formatCop', () {
    test('agrega punto de miles', () {
      expect(formatCop(0), '\$0');
      expect(formatCop(999), '\$999');
      expect(formatCop(15000), '\$15.000');
      expect(formatCop(1250000), '\$1.250.000');
      expect(formatCop(-2500), '-\$2.500');
    });
  });

  group('computeBalances', () {
    Account cuenta(int id, int inicial) => Account()
      ..id = id
      ..name = 'c$id'
      ..initialBalance = inicial;

    Expense gasto(int accountId, int amount) => Expense()
      ..title = 'g'
      ..amount = amount
      ..date = DateTime(2026, 12, 1)
      ..category = 'Otro'
      ..accountId = accountId
      ..type = ExpenseType.hormiga;

    Income ingreso(int accountId, int amount) => Income()
      ..accountId = accountId
      ..amount = amount
      ..date = DateTime(2026, 12, 1);

    test('saldo = inicial + ingresos - gastos, por cuenta', () {
      final balances = computeBalances(
        [cuenta(1, 100000), cuenta(2, 50000)],
        [gasto(1, 3000), gasto(1, 7000), gasto(2, 50000)],
        [ingreso(1, 20000)],
      );
      expect(balances, {1: 110000, 2: 0});
    });

    test('ignora movimientos de cuentas archivadas o inexistentes', () {
      final balances = computeBalances([cuenta(1, 1000)], [gasto(99, 500)], [ingreso(99, 500)]);
      expect(balances, {1: 1000});
    });
  });
}
