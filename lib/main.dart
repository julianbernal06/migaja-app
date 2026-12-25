import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import 'dashboard_screen.dart';
import 'expense.dart';
import 'expense_provider.dart';

void main() async {
  // Asegura que los widgets nativos estén listos antes de usar directorios locales
  WidgetsFlutterBinding.ensureInitialized();

  // Ruta del dispositivo para guardar los datos offline
  final dir = await getApplicationDocumentsDirectory();

  final isar = await Isar.open(
    [AccountSchema, ExpenseSchema, IncomeSchema],
    directory: dir.path,
  );

  runApp(
    ProviderScope(
      overrides: [isarProvider.overrideWithValue(isar)],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Control de Gastos',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF98FF98)),
        useMaterial3: true,
      ),
      home: const DashboardScreen(),
    );
  }
}
