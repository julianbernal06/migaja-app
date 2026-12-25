import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/core/money.dart';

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
}
