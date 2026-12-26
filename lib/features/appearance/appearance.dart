import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/data/repositories/settings_repository.dart';
import 'package:gastos_hormiga/shared/theme.dart';

/// Tema elegido (Sistema / Claro / Oscuro).
/// Es la única parte que conoce la clave `app.theme`.
abstract final class AppearancePrefs {
  static const _key = 'app.theme';

  static ThemeMode themeModeOf(Map<String, String> settings) =>
      ThemeMode.values.firstWhere((m) => m.name == settings[_key], orElse: () => ThemeMode.system);

  static Future<void> setThemeMode(SettingsRepository s, ThemeMode mode) => s.set(_key, mode.name);
}

final themeModeProvider = Provider<ThemeMode>(
  (ref) => AppearancePrefs.themeModeOf(ref.watch(settingsProvider).value ?? const {}),
);

/// Diálogo para elegir el tema.
class AppearanceDialog extends ConsumerWidget {
  const AppearanceDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(themeModeProvider);
    final settings = ref.read(reposProvider).settings;
    const options = [
      (ThemeMode.system, Icons.brightness_auto_outlined, 'Como el sistema', 'Cambia solo con tu celular'),
      (ThemeMode.light, Icons.light_mode_outlined, 'Claro', null),
      (ThemeMode.dark, Icons.dark_mode_outlined, 'Oscuro', null),
    ];
    return AlertDialog(
      title: const Text('Apariencia'),
      contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (mode, icon, label, hint) in options)
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              subtitle: hint == null ? null : Text(hint),
              selected: mode == current,
              selectedTileColor: context.colors.primaryContainer.withValues(alpha: 0.5),
              trailing: mode == current ? Icon(Icons.check_rounded, color: context.colors.primary) : null,
              onTap: () => AppearancePrefs.setThemeMode(settings, mode),
            ),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Listo'))],
    );
  }
}
