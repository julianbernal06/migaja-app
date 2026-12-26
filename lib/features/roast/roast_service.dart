import 'package:gastos_hormiga/core/clock.dart';
import 'package:gastos_hormiga/data/app_repositories.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/features/roast/roast_engine.dart';
import 'package:gastos_hormiga/features/roast/roast_prefs.dart';
import 'package:gastos_hormiga/features/wizard/profile_prefs.dart';

/// Junta los datos de la base, le pregunta al motor y recuerda lo que mostró.
class RoastService {
  RoastService(this._repos, {this.clock = systemClock});
  final AppRepositories _repos;
  final Clock clock;

  /// Texto del comentario para un gasto recién creado, o null.
  Future<String?> afterSave(int movementId) async {
    final settings = await _repos.settings.all();
    final prefs = RoastPrefs.fromSettings(settings);
    if (!prefs.enabled) return null;

    final saved = await _repos.movements.byId(movementId);
    if (saved == null) return null;
    final now = clock();
    final mes = monthOf(saved.date);
    final profile = ProfilePrefs.fromSettings(settings);

    final roast = pickRoast(RoastInput(
      saved: saved,
      category: saved.categoryId == null ? null : await _repos.categories.byId(saved.categoryId!),
      monthMovements: await _repos.movements.between(mes, nextMonth(mes)),
      budgets: await _repos.budgets.all(),
      recentMovements: await _repos.movements.between(now.subtract(const Duration(days: 30)), now.add(const Duration(days: 1))),
      now: now,
      level: prefs.level,
      recentPhraseIds: prefs.recentIds,
      shownToday: prefs.shownOn(now),
      payday: profile.payday,
      salary: profile.salary,
      totalBalance: await _availableBalance(),
    ));
    if (roast == null) return null;

    await prefs.recordShown(_repos.settings, roast.phrase.id, now, memory: roastMemory);
    return roast.text;
  }

  /// Plata disponible para el día a día: sin las cuentas de apartado.
  Future<int> _availableBalance() async {
    final balances = await _repos.accounts.balances();
    final reservadas = {for (final a in await _repos.accounts.active()) if (a.reserved) a.id};
    return balances.entries.where((e) => !reservadas.contains(e.key)).fold<int>(0, (s, e) => s + e.value);
  }
}
