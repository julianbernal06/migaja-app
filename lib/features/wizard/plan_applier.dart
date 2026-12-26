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
/// - Las categorías del grupo "Fijos" quedan marcadas como fijas.
/// - Las cuentas de apartado y ahorro quedan marcadas como "apartado".
/// - Las categorías de fábrica sin uso que el plan no necesita se quitan.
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
            id = await repos.categories.add(line.name, line.icon, line.color, fixed: line.group == PlanGroup.fijos);
          } else {
            id = existing.id;
            if (existing.archived) await repos.categories.unarchive(id);
            await repos.categories.setFixed(id, line.group == PlanGroup.fijos);
          }
          await repos.budgets.set(categoryId: id, amount: line.amount);
        case LineKind.hormigaCap:
          await repos.budgets.set(expenseType: ExpenseType.hormiga, amount: line.amount);
        case LineKind.apartado:
        case LineKind.ahorro:
          if (accountsToCreate.contains(line.name) && await repos.accounts.activeByName(line.name) == null) {
            await repos.accounts.add(line.name, 0, reserved: true);
          }
      }
    }

    // Las categorías de fábrica que el plan no usa y que nunca se han usado
    // se quitan: si quedan, el formulario las ofrece y esos gastos se
    // escapan del presupuesto. Las que ya tienen gastos se respetan.
    // También se respetan las que tienen un tope puesto a mano.
    final enElPlan = {for (final l in plan.lines) l.name.toLowerCase()};
    final conTope = {for (final b in await repos.budgets.all()) b.categoryId};
    for (final c in defaultCategories) {
      final nombre = c.name.value;
      if (enElPlan.contains(nombre.toLowerCase())) continue;
      final existente = await repos.categories.byName(nombre);
      if (existente == null || existente.archived || conTope.contains(existente.id)) continue;
      if (await repos.categories.hasMovements(existente.id)) continue;
      await repos.categories.remove(existente.id);
    }

    await ProfilePrefs.save(repos.settings, profile);
  });
}
