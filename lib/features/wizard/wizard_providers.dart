import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/features/wizard/profile_prefs.dart';

/// Perfil del asistente y si ya se hizo.
final profilePrefsProvider = Provider<ProfilePrefs>(
  (ref) => ProfilePrefs.fromSettings(ref.watch(settingsProvider).value ?? const {}),
);
