import 'package:gastos_hormiga/data/repositories/settings_repository.dart';
import 'package:gastos_hormiga/features/roast/roast_phrases.dart';

/// Preferencias y memoria de los comentarios graciosos.
/// Es la única clase que conoce las claves `roast.*`.
class RoastPrefs {
  const RoastPrefs({
    this.enabled = true,
    this.level = RoastLevel.sarcastico,
    this.recentIds = const [],
    this.shownDay,
    this.shownCount = 0,
  });

  factory RoastPrefs.fromSettings(Map<String, String> s) {
    final today = s[_today]?.split('|');
    return RoastPrefs(
      enabled: s[_enabled] != '0',
      level: RoastLevel.values.firstWhere((l) => l.name == s[_level], orElse: () => RoastLevel.sarcastico),
      recentIds: s[_recent]?.split(',').where((x) => x.isNotEmpty).toList() ?? const [],
      shownDay: today?.first,
      shownCount: today == null || today.length < 2 ? 0 : int.tryParse(today[1]) ?? 0,
    );
  }

  static const _enabled = 'roast.enabled'; // '1' / '0'
  static const _level = 'roast.level'; // nombre de RoastLevel
  static const _recent = 'roast.recent'; // ids separados por coma
  static const _today = 'roast.today'; // 'aaaa-m-d|cantidad'

  final bool enabled;
  final RoastLevel level;

  /// Frases mostradas hace poco (la más reciente primero).
  final List<String> recentIds;
  final String? shownDay;
  final int shownCount;

  /// Cuántos comentarios se mostraron el [day] dado.
  int shownOn(DateTime day) => shownDay == _dayKey(day) ? shownCount : 0;

  static Future<void> setEnabled(SettingsRepository s, bool enabled) => s.set(_enabled, enabled ? '1' : '0');

  static Future<void> setLevel(SettingsRepository s, RoastLevel level) => s.set(_level, level.name);

  /// Recuerda que se mostró [phraseId] hoy (para el tope diario y no repetir).
  Future<void> recordShown(SettingsRepository s, String phraseId, DateTime day, {required int memory}) async {
    await s.set(_today, '${_dayKey(day)}|${shownOn(day) + 1}');
    await s.set(_recent, [phraseId, ...recentIds].take(memory).join(','));
  }

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
}
