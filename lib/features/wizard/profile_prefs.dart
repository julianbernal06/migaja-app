import 'package:gastos_hormiga/data/repositories/settings_repository.dart';
import 'package:gastos_hormiga/features/wizard/budget_profile.dart';

enum WizardState { pending, done, skipped }

/// Perfil guardado por el asistente y si ya se hizo.
/// Es la única clase que conoce las claves `profile` y `wizard.done`.
class ProfilePrefs {
  const ProfilePrefs({this.profile, this.wizardState = WizardState.pending});

  factory ProfilePrefs.fromSettings(Map<String, String> s) {
    final raw = s[_profile];
    return ProfilePrefs(
      profile: raw == null ? null : BudgetProfile.decode(raw),
      wizardState: switch (s[_wizard]) {
        '1' => WizardState.done,
        'skip' => WizardState.skipped,
        _ => WizardState.pending,
      },
    );
  }

  static const _profile = 'profile'; // respuestas en JSON
  static const _wizard = 'wizard.done'; // '1' al aplicar, 'skip' si lo pospone

  final BudgetProfile? profile;
  final WizardState wizardState;

  int? get payday => profile?.payday;
  int? get salary => profile?.salary;

  /// Guarda las respuestas y marca el asistente como hecho.
  static Future<void> save(SettingsRepository s, BudgetProfile profile) async {
    await s.set(_profile, profile.encode());
    await s.set(_wizard, '1');
  }

  static Future<void> skipWizard(SettingsRepository s) => s.set(_wizard, 'skip');
}
