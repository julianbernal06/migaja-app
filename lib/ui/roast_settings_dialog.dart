import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../roast/roast_phrases.dart';
import '../roast/roast_service.dart';

/// Ajustes de los comentarios graciosos: encendido y nivel de picante.
class RoastSettingsDialog extends ConsumerWidget {
  const RoastSettingsDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value ?? const {};
    final repo = ref.read(repositoryProvider);
    final enabled = settings[RoastKeys.enabled] != '0';
    final level = RoastLevel.values.firstWhere(
      (l) => l.name == settings[RoastKeys.level],
      orElse: () => RoastLevel.sarcastico,
    );

    return AlertDialog(
      title: const Text('Comentarios graciosos'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Comentar mis gastos'),
            subtitle: const Text('Máximo 3 al día, más los avisos de presupuesto'),
            value: enabled,
            onChanged: (v) => repo.setSetting(RoastKeys.enabled, v ? '1' : '0'),
          ),
          const SizedBox(height: 12),
          const Text('Nivel de picante'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (l, label) in const [
                (RoastLevel.suave, '😇 Suave'),
                (RoastLevel.sarcastico, '😏 Sarcástico'),
                (RoastLevel.sinPiedad, '🔥 Sin piedad'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: level == l,
                  onSelected: enabled ? (_) => repo.setSetting(RoastKeys.level, l.name) : null,
                ),
            ],
          ),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Listo'))],
    );
  }
}
