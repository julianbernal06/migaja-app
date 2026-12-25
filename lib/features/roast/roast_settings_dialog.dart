import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/features/roast/roast_phrases.dart';
import 'package:gastos_hormiga/features/roast/roast_prefs.dart';
import 'package:gastos_hormiga/features/roast/roast_providers.dart';

/// Ajustes de los comentarios graciosos: encendido y nivel de picante.
class RoastSettingsDialog extends ConsumerWidget {
  const RoastSettingsDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(roastPrefsProvider);
    final settings = ref.read(reposProvider).settings;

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
            value: prefs.enabled,
            onChanged: (v) => RoastPrefs.setEnabled(settings, v),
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
                  selected: prefs.level == l,
                  onSelected: prefs.enabled ? (_) => RoastPrefs.setLevel(settings, l) : null,
                ),
            ],
          ),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Listo'))],
    );
  }
}
