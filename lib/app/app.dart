import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:gastos_hormiga/features/dashboard/dashboard_screen.dart';
import 'package:gastos_hormiga/shared/theme.dart';

class GastosHormigaApp extends StatelessWidget {
  const GastosHormigaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gastos Hormiga',
      debugShowCheckedModeBanner: false,
      // Español de Colombia para el calendario y los textos del sistema
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildAppTheme(),
      home: const DashboardScreen(),
    );
  }
}
