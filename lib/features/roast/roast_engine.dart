import 'dart:math';

import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/features/roast/roast_phrases.dart';

/// Máximo de comentarios por día (los de presupuesto no cuentan el tope).
const roastDailyCap = 3;

/// Cuántas frases recientes se evitan repetir.
const roastMemory = 8;

/// Todo lo que el motor necesita saber para decidir. Sin base de datos,
/// para poder probarlo fácil.
class RoastInput {
  RoastInput({
    required this.saved,
    required this.category,
    required this.monthMovements,
    required this.budgets,
    required this.recentMovements,
    required this.now,
    this.level = RoastLevel.sarcastico,
    this.recentPhraseIds = const [],
    this.shownToday = 0,
    this.payday,
    this.salary,
    this.totalBalance,
  });

  /// Día de pago (del asistente), nómina y saldo total actual.
  final int? payday;
  final int? salary;
  final int? totalBalance;

  /// El gasto que se acaba de guardar.
  final Movement saved;
  final ExpenseCategory? category;

  /// Movimientos del mes del gasto (incluyéndolo).
  final List<Movement> monthMovements;
  final List<Budget> budgets;

  /// Movimientos de los últimos ~30 días (para rachas).
  final List<Movement> recentMovements;
  final DateTime now;
  final RoastLevel level;
  final List<String> recentPhraseIds;
  final int shownToday;
}

class Roast {
  const Roast(this.phrase, this.text);
  final Phrase phrase;
  final String text;
}

const _eatingOutWords = [
  'comida fuera', 'restaurante', 'domicilio', 'rappi', 'didi food', 'ifood', 'corrientazo', 'almuerzo',
  'hamburguesa', 'pizza', 'perro caliente', 'salchipapa', 'combo', 'comida rapida', 'pollo', 'empanada',
];
const _onlineWords = [
  'online', 'en linea', 'temu', 'shein', 'mercado libre', 'mercadolibre', 'amazon', 'aliexpress', 'falabella',
];
const _deliveryWords = ['domicilio', 'rappi', 'didi food', 'ifood'];

String _normalize(String s) {
  const from = 'áéíóúüñ';
  const to = 'aeiouun';
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

bool _mentions(String text, List<String> words) {
  final t = _normalize(text);
  return words.any(t.contains);
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String _hora(DateTime d) {
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  return '$h12:$mm ${d.hour < 12 ? 'a. m.' : 'p. m.'}';
}

/// Días que faltan para el próximo pago (0 = hoy). Si el día de pago no
/// existe en el mes (ej. 31 en noviembre), se toma el último día.
int? daysUntilPayday(int? payday, DateTime now) {
  if (payday == null) return null;
  final today = DateTime(now.year, now.month, now.day);
  DateTime payIn(int year, int month) {
    final last = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, payday > last ? last : payday);
  }

  var next = payIn(now.year, now.month);
  if (next.isBefore(today)) next = payIn(now.year, now.month + 1);
  return next.difference(today).inDays;
}

/// Elige el comentario para un gasto recién guardado, o null si no toca.
Roast? pickRoast(RoastInput i, {Random? random}) {
  final rnd = random ?? Random();
  final m = i.saved;
  if (m.kind != MovementKind.expense) return null;

  final isHormiga = m.expenseType == ExpenseType.hormiga;
  final text = '${m.title} ${i.category?.name ?? ''}';
  final isEatingOut = _mentions(text, _eatingOutWords);
  final isOnline = _mentions(text, _onlineWords);
  final values = <String, String>{
    'titulo': m.title.isEmpty ? (i.category?.name ?? 'eso') : m.title,
    'monto': formatCop(m.amount),
    'categoria': i.category?.name ?? 'esa categoría',
    'dia': '${i.now.day}',
    'hora': _hora(m.date),
  };

  // Candidatos en orden de prioridad.
  final triggers = <RoastTrigger>[];

  // 1. Presupuestos que este gasto acaba de cruzar.
  // Los topes de categorías fijas (arriendo, cuotas...) no se comentan: pagarlos completos
  // es lo esperado, no un exceso.
  final categoriaFija = i.category?.fixed ?? false;
  for (final b in i.budgets.where((b) => !(b.categoryId != null && categoriaFija) && budgetApplies(b, m))) {
    final after = i.monthMovements.where((x) => budgetApplies(b, x)).fold(0, (s, x) => s + x.amount);
    final before = after - m.amount;
    final nombre = b.expenseType == ExpenseType.hormiga ? 'antojos' : (i.category?.name ?? 'esa categoría');
    if (before <= b.amount && after > b.amount) {
      triggers.add(RoastTrigger.budgetExceeded);
      values['categoria'] = nombre;
    } else if (before < b.amount * 0.8 && after >= b.amount * 0.8) {
      triggers.add(RoastTrigger.budget80);
      values['categoria'] = nombre;
      values['pct'] = '${(after * 100 / b.amount).round()}';
    }
  }

  // 2. Cerca del día de pago con poca plata (menos del 15% de la nómina).
  final faltan = daysUntilPayday(i.payday, i.now);
  final saldo = i.totalBalance;
  if (faltan != null && faltan >= 1 && faltan <= 7 && saldo != null) {
    final umbral = (i.salary ?? 0) > 0 ? i.salary! * 0.15 : 200000;
    if (saldo < umbral) {
      triggers.add(RoastTrigger.nearPayday);
      values['faltan'] = '$faltan';
      values['saldo'] = formatCop(saldo);
    }
  }

  // 3. Muchos antojos el mismo día.
  if (isHormiga) {
    final n = i.monthMovements.where((x) => x.expenseType == ExpenseType.hormiga && _sameDay(x.date, m.date)).length;
    if (n >= 3) {
      triggers.add(RoastTrigger.manyToday);
      values['n'] = '$n';
    }
  }

  // 3. Antojo o domicilio de noche (solo si es de hoy, no uno registrado después).
  final deNoche = m.date.hour >= 22 || m.date.hour < 5;
  if (deNoche && _sameDay(m.date, i.now) && (isHormiga || isEatingOut || _mentions(text, _deliveryWords))) {
    triggers.add(_mentions(text, _deliveryWords) ? RoastTrigger.lateNightDelivery : RoastTrigger.lateNight);
  }

  // 4. Fugas por tipo de compra.
  if (isOnline) triggers.add(RoastTrigger.online);
  if (isEatingOut) triggers.add(RoastTrigger.eatingOut);

  // 5. Proyección anual de antojos (de vez en cuando, si es significativa).
  if (isHormiga) {
    final mes = DateTime(m.date.year, m.date.month);
    final esMesActual = mes.year == i.now.year && mes.month == i.now.month;
    final totalMes = i.monthMovements.where((x) => x.expenseType == ExpenseType.hormiga).fold(0, (s, x) => s + x.amount);
    final diasMes = DateTime(mes.year, mes.month + 1, 0).day;
    final diasTranscurridos = esMesActual ? i.now.day : diasMes;
    final anual = (totalMes / diasTranscurridos * diasMes * 12).round();
    if (anual >= 500000 && rnd.nextDouble() < 0.35) {
      triggers.add(RoastTrigger.projection);
      values['proyeccion'] = formatCop((anual / 1000).round() * 1000);
    }
    triggers.add(RoastTrigger.hormiga);
  }

  // 6. Racha buena: gasto no hormiga y hace 3+ días que no hay antojos.
  if (!isHormiga) {
    final antojos = i.recentMovements.where((x) => x.expenseType == ExpenseType.hormiga && x.id != m.id).toList();
    if (antojos.isNotEmpty) {
      final ultimo = antojos.map((x) => x.date).reduce((a, b) => a.isAfter(b) ? a : b);
      final dias = DateTime(i.now.year, i.now.month, i.now.day)
          .difference(DateTime(ultimo.year, ultimo.month, ultimo.day))
          .inDays;
      if (dias >= 3) {
        triggers.add(RoastTrigger.goodStreak);
        values['dias'] = '$dias';
      }
    }
  }

  // Tope diario: los avisos de presupuesto siempre pasan.
  const presupuesto = {RoastTrigger.budgetExceeded, RoastTrigger.budget80};
  final permitidos = i.shownToday >= roastDailyCap ? triggers.where(presupuesto.contains) : triggers;

  for (final t in permitidos) {
    final opciones = roastPhrases
        .where((p) => p.trigger == t && p.level.index <= i.level.index && !i.recentPhraseIds.contains(p.id))
        .toList();
    if (opciones.isEmpty) continue;
    // Preferir frases del nivel elegido; las suaves quedan de respaldo.
    final delNivel = opciones.where((p) => p.level == i.level).toList();
    final pool = delNivel.isNotEmpty ? delNivel : opciones;
    final phrase = pool[rnd.nextInt(pool.length)];
    return Roast(phrase, _fill(phrase.text, values));
  }
  return null;
}

String _fill(String template, Map<String, String> values) =>
    template.replaceAllMapped(RegExp(r'\{(\w+)\}'), (match) => values[match[1]] ?? match[0]!);
