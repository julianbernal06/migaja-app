import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/features/roast/roast_prefs.dart';
import 'package:gastos_hormiga/features/roast/roast_service.dart';

final roastPrefsProvider = Provider<RoastPrefs>(
  (ref) => RoastPrefs.fromSettings(ref.watch(settingsProvider).value ?? const {}),
);

final roastServiceProvider = Provider<RoastService>(
  (ref) => RoastService(ref.watch(reposProvider), clock: ref.watch(clockProvider)),
);
