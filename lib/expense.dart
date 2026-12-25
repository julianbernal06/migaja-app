import 'package:isar/isar.dart';

part 'expense.g.dart';

/// Cuenta o bolsillo de dinero (Efectivo, Nequi, Bancolombia...).
///
/// El saldo NO se guarda: se calcula como
/// `initialBalance + ingresos - gastos` (ver `computeBalances`).
/// Así el saldo siempre se puede reconstruir desde el historial.
@collection
class Account {
  Id id = Isar.autoIncrement;

  late String name;

  /// Saldo con el que se creó la cuenta, en pesos.
  late int initialBalance;

  /// Las cuentas con movimientos no se borran, se archivan: dejan de
  /// aparecer y de sumar al saldo total, pero su historial se conserva.
  @Index()
  bool archived = false;
}

@collection
class Expense {
  Id id = Isar.autoIncrement;

  late String title;

  /// Monto en pesos.
  late int amount;

  @Index()
  late DateTime date;

  late String category; // Ej: Arriendo, Internet, Ocio, Universidad

  @Index()
  late int accountId; // Cuenta de donde salió el dinero

  @enumerated
  late ExpenseType type;
}

/// Entrada de dinero a una cuenta (recarga, mesada, pago...).
@collection
class Income {
  Id id = Isar.autoIncrement;

  /// Monto en pesos.
  late int amount;

  @Index()
  late DateTime date;

  @Index()
  late int accountId;

  String note = '';
}

enum ExpenseType {
  fijo,
  variable,
  hormiga,
}
