import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/features/appearance/appearance.dart';
import 'package:gastos_hormiga/features/dashboard/dashboard_screen.dart';
import 'package:gastos_hormiga/shared/theme.dart';

class GastosHormigaApp extends ConsumerWidget {
  const GastosHormigaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Gastos Hormiga',
      debugShowCheckedModeBanner: false,
      // Español de Colombia para el calendario y los textos del sistema
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildAppTheme(),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      home: const DashboardScreen(),
    );
  }
}
