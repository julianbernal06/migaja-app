import 'package:gastos_hormiga/data/app_repositories.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/wizard/budget_planner.dart';
import 'package:gastos_hormiga/features/wizard/budget_profile.dart';
import 'package:gastos_hormiga/features/wizard/profile_prefs.dart';

/// Convierte el plan en datos reales: categorías, topes y cuentas.
/// Todo en una transacción: si algo falla, no queda nada a medias.
///
/// - Las categorías se buscan por nombre; si no existen se crean, y si
///   estaban archivadas se reactivan.
/// - Los topes que no están en el plan no se tocan.
/// - [accountsToCreate]: nombres de líneas de apartado/ahorro para las que
///   se crea una cuenta (si no hay ya una activa con ese nombre).
/// - [mainAccount]: cuenta principal opcional (para quien no tiene cuentas).
Future<void> applyPlan(
  AppRepositories repos,
  BudgetPlan plan,
  BudgetProfile profile, {
  Set<String> accountsToCreate = const {},
  (String, int)? mainAccount,
}) {
  return repos.transaction(() async {
    if (mainAccount != null && await repos.accounts.activeByName(mainAccount.$1) == null) {
      await repos.accounts.add(mainAccount.$1, mainAccount.$2);
    }

    for (final line in plan.lines) {
      switch (line.kind) {
        case LineKind.budget:
          final existing = await repos.categories.byName(line.name);
          final int id;
          if (existing == null) {
            id = await repos.categories.add(line.name, line.icon, line.color);
          } else {
            id = existing.id;
            if (existing.archived) await repos.categories.unarchive(id);
          }
          await repos.budgets.set(categoryId: id, amount: line.amount);
        case LineKind.hormigaCap:
          await repos.budgets.set(expenseType: ExpenseType.hormiga, amount: line.amount);
        case LineKind.apartado:
        case LineKind.ahorro:
          if (accountsToCreate.contains(line.name) && await repos.accounts.activeByName(line.name) == null) {
            await repos.accounts.add(line.name, 0);
          }
      }
    }

    await ProfilePrefs.save(repos.settings, profile);
  });
}
