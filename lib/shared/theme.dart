import 'package:flutter/material.dart';

/// Colores con significado. Usar estos en vez de `Colors.red` sueltos:
/// si mañana cambia la marca, se cambia en un solo lugar.
abstract final class AppColors {
  static const mint = Color(0xFF98FF98);
  static const expense = Color(0xFFD32F2F);
  static const income = Color(0xFF388E3C);
  static const warning = Colors.orange;
  static const hormiga = Colors.orange;
  static const danger = Colors.red;
  static const muted = Colors.grey;
}

/// Color de una barra de presupuesto según qué tan cerca está del tope.
Color budgetColor(double ratio) => ratio >= 1
    ? AppColors.danger
    : ratio >= 0.8
        ? AppColors.warning
        : Colors.green;

/// Botón principal ancho (Guardar, Aplicar...).
final primaryButtonStyle = ElevatedButton.styleFrom(
  backgroundColor: AppColors.mint,
  minimumSize: const Size(double.infinity, 50),
);

ThemeData buildAppTheme() => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: AppColors.mint),
      useMaterial3: true,
    );
