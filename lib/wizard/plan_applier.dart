import '../data/database.dart';
import '../data/repository.dart';
import 'budget_planner.dart';
import 'budget_profile.dart';

/// Claves de ajustes que guarda el asistente.
abstract final class ProfileKeys {
  static const profile = 'profile'; // respuestas en JSON
  static const payday = 'profile.payday';
  static const salary = 'profile.salary';
  static const wizardDone = 'wizard.done'; // '1' al aplicar, 'skip' si lo pospone
}

/// Convierte el plan en datos reales: categorías, topes y cuentas.
///
/// - Las categorías se buscan por nombre; si no existen se crean, y si
///   estaban archivadas se reactivan.
/// - Los topes que no están en el plan no se tocan.
/// - [accountsToCreate]: nombres de líneas de apartado/ahorro para las que
///   se crea una cuenta (si no hay ya una activa con ese nombre).
/// - [mainAccount]: cuenta principal opcional (para quien no tiene cuentas).
Future<void> applyPlan(
  FinanceRepository repo,
  BudgetPlan plan,
  BudgetProfile profile, {
  Set<String> accountsToCreate = const {},
  (String, int)? mainAccount,
}) {
  return repo.transaction(() async {
    if (mainAccount != null && await repo.activeAccountByName(mainAccount.$1) == null) {
      await repo.addAccount(mainAccount.$1, mainAccount.$2);
    }

    for (final line in plan.lines) {
      switch (line.kind) {
        case LineKind.budget:
          final existing = await repo.categoryByName(line.name);
          final int id;
          if (existing == null) {
            id = await repo.addCategory(line.name, line.icon, line.color);
          } else {
            id = existing.id;
            if (existing.archived) await repo.unarchiveCategory(id);
          }
          await repo.setBudget(categoryId: id, amount: line.amount);
        case LineKind.hormigaCap:
          await repo.setBudget(expenseType: ExpenseType.hormiga, amount: line.amount);
        case LineKind.apartado:
        case LineKind.ahorro:
          if (accountsToCreate.contains(line.name) && await repo.activeAccountByName(line.name) == null) {
            await repo.addAccount(line.name, 0);
          }
      }
    }

    await repo.setSetting(ProfileKeys.profile, profile.encode());
    await repo.setSetting(ProfileKeys.salary, '${profile.salary}');
    if (profile.payday != null) await repo.setSetting(ProfileKeys.payday, '${profile.payday}');
    await repo.setSetting(ProfileKeys.wizardDone, '1');
  });
}
