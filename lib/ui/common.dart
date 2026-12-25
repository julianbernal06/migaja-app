import 'package:flutter/material.dart';

const mint = Color(0xFF98FF98);

final primaryButtonStyle = ElevatedButton.styleFrom(
  backgroundColor: mint,
  minimumSize: const Size(double.infinity, 50),
);

const meses = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

/// "25 dic 2026"
String formatDate(DateTime d) => '${d.day} ${meses[d.month - 1].substring(0, 3).toLowerCase()} ${d.year}';

/// Muestra un comentario gracioso abajo de la pantalla.
void showRoast(ScaffoldMessengerState messenger, String text) {
  messenger.clearSnackBars();
  messenger.showSnackBar(SnackBar(
    content: Text(text, style: const TextStyle(fontSize: 15)),
    behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 6),
    showCloseIcon: true,
  ));
}

Future<bool> confirm(BuildContext context, {required String title, required String message, required String action}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(action, style: const TextStyle(color: Colors.red)),
        ),
      ],
    ),
  );
  return ok ?? false;
}
