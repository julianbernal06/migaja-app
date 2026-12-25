import 'package:gastos_hormiga/data/repositories/settings_repository.dart';

enum ReviewState { pending, done, skipped }

/// Si el cierre de cada mes ya se vio o se descartó.
/// Es el único lugar que conoce las claves `review.*`.
abstract final class ReviewPrefs {
  static String _key(DateTime month) => 'review.${month.year}-${month.month}';

  static ReviewState stateOf(Map<String, String> settings, DateTime month) => switch (settings[_key(month)]) {
        '1' => ReviewState.done,
        'skip' => ReviewState.skipped,
        _ => ReviewState.pending,
      };

  static Future<void> markDone(SettingsRepository s, DateTime month) => s.set(_key(month), '1');

  static Future<void> skip(SettingsRepository s, DateTime month) => s.set(_key(month), 'skip');
}
