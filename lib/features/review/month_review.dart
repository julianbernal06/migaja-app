import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';

/// Resultado de un tope en el mes.
enum Verdict { sobrado, bien, justo, pasado }

class ReviewLine {
  ReviewLine({required this.status, required this.name});
  final BudgetStatus status;
  final String name;

  Verdict get verdict => switch (status.ratio) {
        > 1.0 => Verdict.pasado,
        >= 0.9 => Verdict.justo,
        >= 0.6 => Verdict.bien,
        _ => Verdict.sobrado,
      };
}

/// Un ajuste propuesto para el mes siguiente.
class Suggestion {
  Suggestion({
    required this.name,
    required this.current,
    required this.proposed,
    required this.reason,
    this.categoryId,
    this.expenseType,
  });

  final String name;
  final int? categoryId;
  final ExpenseType? expenseType;

  /// Tope actual (null si la categoría no tenía tope).
  final int? current;
  final int proposed;
  final String reason;
}

/// Un antojo que se repite (agrupado por descripción).
class TopAntojo {
  TopAntojo(this.title, this.count, this.total);
  final String title;
  final int count;
  final int total;
}

class MonthReview {
  MonthReview({
    required this.month,
    required this.summary,
    required this.lines,
    required this.unbudgeted,
    required this.topAntojos,
    required this.suggestions,
    required this.headline,
  });

  final DateTime month;
  final MonthSummary summary;
  final List<ReviewLine> lines;

  /// Categorías con gasto pero sin tope: nombre → total.
  final Map<String, int> unbudgeted;
  final List<TopAntojo> topAntojos;
  final List<Suggestion> suggestions;
  final String headline;

  int get balance => summary.ingresos - summary.gastado;
  bool get hasData => summary.gastado > 0 || summary.ingresos > 0;
}

int _roundUp(num v) => ((v / 5000).ceil() * 5000).toInt();

String _normalizeTitle(String t) => t.trim().toLowerCase();

/// Analiza un mes cerrado contra los topes actuales. Función pura.
MonthReview reviewMonth({
  required DateTime month,
  required List<Movement> movements, // solo los del mes
  required List<Budget> budgets,
  required Map<int, ExpenseCategory> categories,
}) {
  final summary = MonthSummary.of(movements);
  final statuses = computeBudgetStatus(budgets, movements, categories);
  final lines = [
    for (final s in statuses)
      ReviewLine(status: s, name: s.isTypeBudget ? 'Antojos' : (s.category?.name ?? 'Categoría')),
  ];

  // Gasto en categorías sin tope
  final conTope = budgets.map((b) => b.categoryId).whereType<int>().toSet();
  final unbudgetedById = <int, int>{};
  for (final m in movements.where((m) => m.kind == MovementKind.expense && m.categoryId != null)) {
    if (!conTope.contains(m.categoryId)) {
      unbudgetedById[m.categoryId!] = (unbudgetedById[m.categoryId!] ?? 0) + m.amount;
    }
  }

  // Antojos estrella: agrupados por descripción
  final grupos = <String, (String, int, int)>{};
  for (final m in movements.where((m) => m.expenseType == ExpenseType.hormiga)) {
    final key = _normalizeTitle(m.title.isEmpty ? 'sin descripción' : m.title);
    final prev = grupos[key];
    grupos[key] = (prev?.$1 ?? m.title, (prev?.$2 ?? 0) + 1, (prev?.$3 ?? 0) + m.amount);
  }
  final topAntojos = [for (final g in grupos.values) TopAntojo(g.$1, g.$2, g.$3)]
    ..sort((a, b) => b.total.compareTo(a.total));

  // Sugerencias
  final suggestions = <Suggestion>[];
  for (final l in lines) {
    final s = l.status;
    final esAntojos = s.isTypeBudget;
    switch (l.verdict) {
      case Verdict.pasado:
        final exceso = s.spent / s.limit - 1;
        if (esAntojos) {
          // A los antojos no se les sube el tope: esa es la idea.
          suggestions.add(Suggestion(
            name: l.name,
            expenseType: s.budget.expenseType,
            current: s.limit,
            proposed: s.limit,
            reason: 'Te pasaste ${(exceso * 100).round()}%. Mantén el tope y prueba registrar antes de comprar.',
          ));
        } else if (exceso <= 0.25) {
          suggestions.add(Suggestion(
            name: l.name,
            categoryId: s.budget.categoryId,
            current: s.limit,
            proposed: _roundUp(s.spent),
            reason: 'Te pasaste ${(exceso * 100).round()}%: quizás el tope era muy bajito para tu realidad.',
          ));
        } else {
          suggestions.add(Suggestion(
            name: l.name,
            categoryId: s.budget.categoryId,
            current: s.limit,
            proposed: _roundUp(s.limit * 1.15),
            reason: 'Te pasaste ${(exceso * 100).round()}%. Subirlo todo sería premiar el exceso: '
                'lo subimos un 15% y el resto toca recortarlo.',
          ));
        }
      case Verdict.sobrado:
        if (esAntojos) break; // gastar poco en antojos es la meta
        final propuesto = _roundUp(s.spent > s.limit * 0.5 ? s.spent : s.limit * 0.5);
        if (propuesto < s.limit) {
          suggestions.add(Suggestion(
            name: l.name,
            categoryId: s.budget.categoryId,
            current: s.limit,
            proposed: propuesto,
            reason: 'Solo usaste el ${(s.ratio * 100).round()}%. Bájalo y pasa la diferencia '
                '(${formatCop(s.limit - propuesto)}) al ahorro.',
          ));
        }
      case Verdict.bien:
      case Verdict.justo:
        break;
    }
  }
  for (final MapEntry(key: id, value: total) in unbudgetedById.entries) {
    if (total < 20000) continue; // gastos sueltos pequeños no necesitan tope
    suggestions.add(Suggestion(
      name: categories[id]?.name ?? 'Categoría',
      categoryId: id,
      current: null,
      proposed: _roundUp(total),
      reason: 'Gastaste ${formatCop(total)} aquí sin tope. Ponerle uno te ayuda a verlo venir.',
    ));
  }

  return MonthReview(
    month: month,
    summary: summary,
    lines: lines,
    unbudgeted: {for (final e in unbudgetedById.entries) categories[e.key]?.name ?? 'Categoría': e.value},
    topAntojos: topAntojos.take(3).toList(),
    suggestions: suggestions,
    headline: _headline(lines, summary),
  );
}

/// El veredicto gracioso del mes.
String _headline(List<ReviewLine> lines, MonthSummary summary) {
  if (summary.gastado == 0) return 'Mes sin gastos registrados… ¿o se te olvidó anotar? 🤔';
  final categorias = lines.where((l) => !l.status.isTypeBudget).toList();
  final pasados = categorias.where((l) => l.verdict == Verdict.pasado).length;
  final antojosPasados = lines.any((l) => l.status.isTypeBudget && l.verdict == Verdict.pasado);
  if (categorias.isEmpty) return 'Sin topes no hay con qué comparar, pero aquí va tu resumen 📋';
  if (pasados == 0 && !antojosPasados) return '¡Mes de campeón! Cumpliste todos tus topes 🏆';
  if (pasados == 0 && antojosPasados) return 'Todo bien… menos los antojos. Las hormigas ganaron esta vez 🐜';
  // Se mide cuánto te pasaste en total, no solo cuántos topes: pasarse
  // un poquito en uno no es lo mismo que reventarlos todos.
  final gastado = categorias.fold(0, (s, l) => s + l.status.spent);
  final tope = categorias.fold(0, (s, l) => s + l.status.limit);
  if (gastado <= tope * 1.10) {
    return 'Casi casi: te pasaste en $pasados de ${categorias.length} ${categorias.length == 1 ? 'tope' : 'topes'} 😅';
  }
  return 'Este mes se te fue de las manos 🔥 Tranqui, el siguiente es otra oportunidad';
}
