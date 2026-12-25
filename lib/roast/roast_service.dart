import '../data/repository.dart';
import '../wizard/plan_applier.dart' show ProfileKeys;
import 'roast_engine.dart';
import 'roast_phrases.dart';

/// Claves en la tabla de ajustes.
abstract final class RoastKeys {
  static const enabled = 'roast.enabled'; // '1' / '0'
  static const level = 'roast.level'; // nombre de RoastLevel
  static const recent = 'roast.recent'; // ids separados por coma
  static const today = 'roast.today'; // 'aaaa-mm-dd|cantidad'
}

/// Junta los datos de la base, le pregunta al motor y recuerda lo que mostró.
class RoastService {
  RoastService(this._repo, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;
  final FinanceRepository _repo;
  final DateTime Function() _clock;

  /// Texto del comentario para un gasto recién creado, o null.
  Future<String?> afterSave(int movementId) async {
    if (await _repo.setting(RoastKeys.enabled) == '0') return null;

    final saved = await _repo.movementById(movementId);
    if (saved == null) return null;
    final now = _clock();
    final mes = DateTime(saved.date.year, saved.date.month);
    final hoy = '${now.year}-${now.month}-${now.day}';

    final todayRaw = (await _repo.setting(RoastKeys.today))?.split('|');
    final shownToday = todayRaw != null && todayRaw.first == hoy ? int.tryParse(todayRaw.last) ?? 0 : 0;
    final recent = (await _repo.setting(RoastKeys.recent))?.split(',').where((s) => s.isNotEmpty).toList() ?? [];

    final roast = pickRoast(RoastInput(
      saved: saved,
      category: saved.categoryId == null ? null : await _repo.categoryById(saved.categoryId!),
      monthMovements: await _repo.movementsBetween(mes, DateTime(mes.year, mes.month + 1)),
      budgets: await _repo.budgets(),
      recentMovements: await _repo.movementsBetween(now.subtract(const Duration(days: 30)), now.add(const Duration(days: 1))),
      now: now,
      level: await level(),
      recentPhraseIds: recent,
      shownToday: shownToday,
      payday: int.tryParse(await _repo.setting(ProfileKeys.payday) ?? ''),
      salary: int.tryParse(await _repo.setting(ProfileKeys.salary) ?? ''),
      totalBalance: computeBalances(await _repo.activeAccounts(), await _repo.allMovements())
          .values
          .fold<int>(0, (s, b) => s + b),
    ));
    if (roast == null) return null;

    await _repo.setSetting(RoastKeys.today, '$hoy|${shownToday + 1}');
    final nuevos = [roast.phrase.id, ...recent].take(roastMemory).join(',');
    await _repo.setSetting(RoastKeys.recent, nuevos);
    return roast.text;
  }

  Future<RoastLevel> level() async {
    final raw = await _repo.setting(RoastKeys.level);
    return RoastLevel.values.firstWhere((l) => l.name == raw, orElse: () => RoastLevel.sarcastico);
  }
}
