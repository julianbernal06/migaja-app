import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/features/wizard/budget_profile.dart';

/// Qué hace cada línea del plan al aplicarlo.
enum LineKind {
  /// Tope mensual de una categoría de gasto.
  budget,

  /// Tope de antojos (todo gasto marcado como hormiga).
  hormigaCap,

  /// Plata que se aparta cada mes para un pago que no es mensual
  /// (matrícula, SOAT). Se guarda en una cuenta aparte, no es un tope.
  apartado,

  /// Ahorro / colchón de emergencia. También va a una cuenta aparte.
  ahorro,
}

enum PlanGroup { fijos, flexibles, ahorro }

class PlanLine {
  PlanLine({
    required this.name,
    required this.icon,
    required this.color,
    required this.amount,
    required this.kind,
    required this.group,
    required this.reason,
    this.estimated = false,
  });

  final String name;
  final String icon; // clave de categoryIcons
  final int color;
  int amount;
  final LineKind kind;
  final PlanGroup group;
  String reason;

  /// La persona dijo "no sé" y se usó un valor típico.
  final bool estimated;
}

class BudgetPlan {
  BudgetPlan({required this.salary, required this.lines, required this.warnings, required this.extrasAdvice});

  final int salary;
  final List<PlanLine> lines;
  final List<String> warnings;
  final String extrasAdvice;

  Iterable<PlanLine> group(PlanGroup g) => lines.where((l) => l.group == g);

  /// Total repartido. El tope de antojos no suma: va dentro de los flexibles.
  int get assigned => lines.where((l) => l.kind != LineKind.hormigaCap).fold(0, (s, l) => s + l.amount);
  int total(PlanGroup g) => group(g).where((l) => l.kind != LineKind.hormigaCap).fold(0, (s, l) => s + l.amount);

  /// Si los fijos caben en la nómina.
  bool get feasible => total(PlanGroup.fijos) < salary;
}

/// Redondea a múltiplos de [step] (por defecto $5.000).
int _round(num v, {int step = 5000}) => ((v / step).round() * step).toInt();
int _roundUp(num v, {int step = 10000}) => ((v / step).ceil() * step).toInt();

/// Arma el presupuesto a partir de las respuestas. Función pura.
BudgetPlan planBudget(BudgetProfile p) {
  final s = p.salary;
  final lines = <PlanLine>[];
  final warnings = <String>[];

  PlanLine fijo(String name, String icon, int color, int? dato, num estimado, String reason, {LineKind kind = LineKind.budget}) {
    final line = PlanLine(
      name: name,
      icon: icon,
      color: color,
      amount: dato ?? _round(estimado),
      kind: kind,
      group: PlanGroup.fijos,
      reason: reason,
      estimated: dato == null,
    );
    if (line.amount > 0) lines.add(line);
    return line;
  }

  // ------------------------------------------------------------ Vivienda
  switch (p.housing) {
    case Housing.solo:
      fijo('Arriendo', 'casa', 0xFF5C6BC0, p.housingAmount, s * 0.30, 'Tu arriendo.');
      fijo('Servicios Públicos', 'servicios', 0xFFFFA726, p.utilities, s * 0.06, 'Agua, luz y gas.');
      fijo('Mercado', 'mercado', 0xFF66BB6A, p.groceries, s * 0.12, 'Comida para cocinar en casa.');
    case Housing.compartido:
      fijo('Arriendo', 'casa', 0xFF5C6BC0, p.housingAmount, s * 0.18, 'Tu parte del arriendo.');
      fijo('Servicios Públicos', 'servicios', 0xFFFFA726, p.utilities, s * 0.03, 'Tu parte de agua, luz y gas.');
      fijo('Mercado', 'mercado', 0xFF66BB6A, p.groceries, s * 0.09, 'Tu parte del mercado.');
    case Housing.familia:
      fijo('Aporte a la casa', 'casa', 0xFF5C6BC0, p.housingAmount, s * 0.15,
          'Lo que aportas en tu casa. Normalmente ya incluye servicios y comida.');
      fijo('Mercado', 'mercado', 0xFF66BB6A, p.groceries, 0, 'Mercado que compras aparte de tu aporte.');
    case Housing.propia:
      fijo('Vivienda', 'casa', 0xFF5C6BC0, p.housingAmount, 0, 'Cuota del crédito o gastos de tu vivienda.');
      fijo('Servicios Públicos', 'servicios', 0xFFFFA726, p.utilities, s * 0.06, 'Agua, luz y gas.');
      fijo('Mercado', 'mercado', 0xFF66BB6A, p.groceries, s * 0.12, 'Comida para cocinar en casa.');
  }

  // -------------------------------------------------------------- Celular
  fijo('Celular', 'celular', 0xFF29B6F6, p.phone, 50000, 'Plan o recargas del celular.');

  // ----------------------------------------------------------- Transporte
  switch (p.transport) {
    case Transport.publico:
      fijo('Transporte', 'transporte', 0xFF8D6E63, p.transportAmount, s * 0.05, 'Pasajes del mes.');
    case Transport.apps:
      fijo('Transporte', 'transporte', 0xFF8D6E63, p.transportAmount, s * 0.08, 'Viajes en apps y pasajes.');
    case Transport.moto:
      fijo('Moto', 'moto', 0xFF8D6E63, p.transportAmount, s * 0.06, 'Gasolina del mes.');
      fijo('Apartado moto', 'moto', 0xFF8D6E63, null, 60000,
          'SOAT, tecnomecánica y mantenimiento no son mensuales: apartando esto no te sorprenden.',
          kind: LineKind.apartado);
    case Transport.carro:
      fijo('Carro', 'carro', 0xFF8D6E63, p.transportAmount, s * 0.10, 'Gasolina y parqueaderos del mes.');
      fijo('Apartado carro', 'carro', 0xFF8D6E63, null, 250000,
          'SOAT, tecnomecánica, impuesto y mantenimiento: apartando esto no te sorprenden.',
          kind: LineKind.apartado);
    case Transport.aPie:
      break;
  }

  // ------------------------------------------------------------- Estudio
  if (p.study == Study.pagoMatricula || p.study == Study.pronto) {
    final t = p.tuition;
    if (t == null || t <= 0) {
      warnings.add('No pusiste el valor de la matrícula. Agrégalo para que el plan aparte lo necesario.');
    } else if (p.tuitionPeriod == TuitionPeriod.mensual) {
      fijo('Universidad', 'universidad', 0xFF7E57C2, t, 0, 'Lo que pagas de estudio cada mes.');
    } else {
      final meses = p.tuitionPeriod == TuitionPeriod.semestral ? 6 : 12;
      fijo('Universidad', 'universidad', 0xFF7E57C2, _roundUp(t / meses), 0,
          'Tu matrícula de ${formatCop(t)} dividida en $meses meses. Así, cuando toque pagarla, la plata ya está.',
          kind: LineKind.apartado);
    }
  }

  // -------------------------------------------------------------- Deudas
  final deudas = p.debtPayments > 0
      ? fijo('Deudas', 'deudas', 0xFFFF7043, p.debtPayments, 0, 'Las cuotas de tus tarjetas y créditos.')
      : null;

  final fijos = lines.fold(0, (sum, l) => sum + l.amount);
  final margen = s - fijos;

  // Alertas sobre los fijos
  final vivienda = lines.where((l) => l.icon == 'casa').fold(0, (sum, l) => sum + l.amount);
  if (s > 0 && vivienda > s * 0.40) {
    warnings.add('La vivienda se lleva más del 40% de tu nómina. Es lo que más aprieta el resto del plan.');
  }
  if (s > 0 && p.debtPayments > s * 0.30) {
    warnings.add('Tus cuotas se llevan más del 30% de tu nómina. Evita endeudarte más hasta bajar ese número.');
  }

  if (margen <= 0) {
    warnings.insert(
      0,
      'Tus gastos fijos (${formatCop(fijos)}) son iguales o mayores que tu nómina (${formatCop(s)}). '
      'Antes de pensar en topes, toca bajar algún fijo, renegociar deudas o subir ingresos.',
    );
    return BudgetPlan(salary: s, lines: lines, warnings: warnings, extrasAdvice: _extrasAdvice(p));
  }
  if (margen < s * 0.10) {
    warnings.add('Después de los fijos te queda muy poco (${formatCop(margen)}). El plan va a ser apretado.');
  }

  // ------------------------------------------------- Ahorro y abono extra
  var tasa = switch (p.priority) {
    Priority.salirDeDeudas => p.debtPayments > 0 ? 0.10 : 0.20,
    Priority.equilibrio => 0.20,
    Priority.ahorrarMeta => 0.35,
    Priority.controlar => 0.15,
  };
  if (p.cushion == Cushion.nada || p.cushion == Cushion.menosDeUnMes) tasa = tasa < 0.20 ? 0.20 : tasa;
  if (p.cushion == Cushion.masDeTres && p.priority != Priority.ahorrarMeta) tasa = tasa > 0.15 ? 0.15 : tasa;

  var ahorro = margen * tasa;
  var abono = 0.0;
  if (p.priority == Priority.salirDeDeudas && deudas != null) {
    abono = margen * 0.15;
    deudas.amount += _round(abono);
    deudas.reason = 'Tus cuotas (${formatCop(p.debtPayments)}) más ${formatCop(_round(abono))} de abono extra a capital. '
        'Abona primero a la deuda con el interés más alto.';
  }

  // ------------------------------------------------------- Flexibles
  final pool = margen - ahorro - _round(abono);
  const flexibles = [
    ('Comida fuera', 'comida', 0xFFFF7043, 30, Leak.comidaFuera, 'Almuerzos, domicilios y comidas fuera de casa.'),
    ('Salidas y ocio', 'ocio', 0xFFEC407A, 20, Leak.salidas, 'Planes, salidas y entretenimiento.'),
    ('Cuidado personal', 'cuidado', 0xFFD4E157, 16, null, 'Ropa, aseo, peluquería y salud.'),
    ('Imprevistos', 'otro', 0xFF78909C, 16, null, 'Lo que no se puede planear. Si sobra, pásalo al ahorro.'),
    ('Compras online', 'compras', 0xFF26A69A, 12, Leak.comprasOnline, 'Un tope fijo, no "cuando aparezca algo".'),
    ('Suscripciones', 'suscripcion', 0xFF424242, 6, Leak.suscripciones, 'Streaming, música y apps.'),
  ];
  var repartido = 0;
  for (final (name, icon, color, peso, fuga, reason) in flexibles) {
    final recortar = fuga != null && p.leaks.contains(fuga);
    final amount = _round(pool * peso / 100 * (recortar ? 0.7 : 1));
    if (amount <= 0) continue;
    repartido += amount;
    lines.add(PlanLine(
      name: name,
      icon: icon,
      color: color,
      amount: amount,
      kind: LineKind.budget,
      group: PlanGroup.flexibles,
      reason: recortar ? '$reason Lo bajamos un 30% porque dijiste que aquí se te va la plata.' : reason,
    ));
  }

  // Tope de antojos: va dentro de los flexibles, no se suma aparte.
  final baseAntojos = s * (p.leaks.contains(Leak.antojos) ? 0.03 : 0.04);
  final antojos = _round(baseAntojos < pool * 0.3 ? baseAntojos : pool * 0.3);
  if (antojos > 0) {
    lines.add(PlanLine(
      name: 'Antojos',
      icon: 'cafe',
      color: 0xFFFFA726,
      amount: antojos,
      kind: LineKind.hormigaCap,
      group: PlanGroup.flexibles,
      reason: 'Máximo para gastos hormiga (tintos, snacks, mecato), sea de la categoría que sea. '
          'Son unos ${formatCop(_round(antojos / 30, step: 100))} al día.',
    ));
  }

  // El ahorro absorbe lo recortado y los redondeos, así el plan suma exacto.
  final asignadoSinAhorro = fijos + _round(abono) + repartido;
  ahorro = (s - asignadoSinAhorro).toDouble();
  if (ahorro > 0) {
    lines.add(PlanLine(
      name: 'Ahorro',
      icon: 'ahorro',
      color: 0xFF26A69A,
      amount: ahorro.toInt(),
      kind: LineKind.ahorro,
      group: PlanGroup.ahorro,
      reason: switch (p.cushion) {
        Cushion.nada || Cushion.menosDeUnMes =>
          'Primero arma un colchón de emergencia: la meta es ${formatCop(_round(fijos * 3, step: 100000))} (3 meses de tus fijos).',
        Cushion.unoATres => 'Sigue llenando tu colchón hasta tener de 3 a 6 meses de tus fijos.',
        Cushion.masDeTres => 'Tu colchón ya está bien: esta plata puede ir a tus metas.',
      },
    ));
  }

  return BudgetPlan(salary: s, lines: lines, warnings: warnings, extrasAdvice: _extrasAdvice(p));
}

String _extrasAdvice(BudgetProfile p) {
  if (p.priority == Priority.salirDeDeudas && p.debtPayments > 0) {
    return 'Cuando entre plata extra: 70% a abonar a la deuda más cara y 30% libre.';
  }
  if (p.cushion == Cushion.nada || p.cushion == Cushion.menosDeUnMes) {
    return 'Cuando entre plata extra: 50% al colchón de emergencia, 30% a metas o deudas y 20% libre.';
  }
  if (p.priority == Priority.ahorrarMeta) {
    return 'Cuando entre plata extra: 60% a tu meta, 20% al colchón y 20% libre.';
  }
  return 'Cuando entre plata extra: 50% al ahorro, 30% a metas o deudas y 20% libre. No la cuentes en el presupuesto.';
}
