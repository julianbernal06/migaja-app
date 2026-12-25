import 'dart:convert';

/// Respuestas del asistente "Arma tu presupuesto".
///
/// Los montos son `int?`: `null` significa "no sé" y el planificador usa
/// un estimado (y lo marca como tal).
enum Housing { solo, compartido, familia, propia }

enum Study { ninguno, pagoMatricula, creditoOBeca, pronto }

/// Cada cuántos meses se paga la matrícula.
enum TuitionPeriod { mensual, semestral, anual }

enum Transport { publico, moto, carro, apps, aPie }

enum Cushion { nada, menosDeUnMes, unoATres, masDeTres }

enum Leak { comidaFuera, antojos, salidas, comprasOnline, suscripciones }

enum Priority { salirDeDeudas, equilibrio, ahorrarMeta, controlar }

class BudgetProfile {
  int salary = 0;
  int? payday; // día del mes (1–31)
  int? extras; // promedio mensual de ingresos extra

  Housing housing = Housing.familia;
  int? housingAmount; // arriendo, aporte a la casa o cuota
  int? utilities; // servicios públicos (si no van incluidos)
  int? groceries; // mercado aparte

  Study study = Study.ninguno;
  int? tuition;
  TuitionPeriod tuitionPeriod = TuitionPeriod.semestral;

  Transport transport = Transport.publico;
  int? transportAmount;

  int? phone;
  int debtPayments = 0;

  Cushion cushion = Cushion.nada;
  Set<Leak> leaks = {};
  Priority priority = Priority.controlar;

  Map<String, Object?> toJson() => {
        'salary': salary,
        'payday': payday,
        'extras': extras,
        'housing': housing.name,
        'housingAmount': housingAmount,
        'utilities': utilities,
        'groceries': groceries,
        'study': study.name,
        'tuition': tuition,
        'tuitionPeriod': tuitionPeriod.name,
        'transport': transport.name,
        'transportAmount': transportAmount,
        'phone': phone,
        'debtPayments': debtPayments,
        'cushion': cushion.name,
        'leaks': [for (final l in leaks) l.name],
        'priority': priority.name,
      };

  String encode() => jsonEncode(toJson());

  /// Lee un perfil guardado. Si algo no cuadra (versión vieja), usa valores por defecto.
  static BudgetProfile decode(String raw) {
    final p = BudgetProfile();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
          values.firstWhere((v) => v.name == name, orElse: () => fallback);
      p
        ..salary = j['salary'] as int? ?? 0
        ..payday = j['payday'] as int?
        ..extras = j['extras'] as int?
        ..housing = pick(Housing.values, j['housing'], p.housing)
        ..housingAmount = j['housingAmount'] as int?
        ..utilities = j['utilities'] as int?
        ..groceries = j['groceries'] as int?
        ..study = pick(Study.values, j['study'], p.study)
        ..tuition = j['tuition'] as int?
        ..tuitionPeriod = pick(TuitionPeriod.values, j['tuitionPeriod'], p.tuitionPeriod)
        ..transport = pick(Transport.values, j['transport'], p.transport)
        ..transportAmount = j['transportAmount'] as int?
        ..phone = j['phone'] as int?
        ..debtPayments = j['debtPayments'] as int? ?? 0
        ..cushion = pick(Cushion.values, j['cushion'], p.cushion)
        ..leaks = {for (final l in (j['leaks'] as List? ?? const [])) pick(Leak.values, l, Leak.antojos)}
        ..priority = pick(Priority.values, j['priority'], p.priority);
    } catch (_) {
      // perfil dañado: se empieza de cero
    }
    return p;
  }
}
