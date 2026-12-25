import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/features/review/month_review.dart';
import 'package:gastos_hormiga/features/review/review_prefs.dart';

/// Análisis de un mes (día 1 del mes) contra los topes actuales.
final monthReviewProvider = Provider.family<MonthReview, DateTime>((ref, month) {
  return reviewMonth(
    month: month,
    movements: ref.watch(movementsInMonthProvider(month)).value ?? const [],
    budgets: ref.watch(budgetsProvider).value ?? const [],
    categories: ref.watch(allCategoriesProvider).value ?? const {},
  );
});

/// Si el cierre de un mes ya se vio o se descartó.
final reviewStateProvider = Provider.family<ReviewState, DateTime>(
  (ref, month) => ReviewPrefs.stateOf(ref.watch(settingsProvider).value ?? const {}, month),
);
