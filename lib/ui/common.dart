import 'package:flutter/material.dart';

import '../money.dart';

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

/// Pide un monto en pesos. Devuelve null si se cancela.
Future<int?> askAmount(BuildContext context, {required String title, int? initial}) {
  return showDialog<int>(context: context, builder: (_) => _AmountDialog(title: title, initial: initial));
}

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.title, this.initial});
  final String title;
  final int? initial;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final _controller = TextEditingController(text: widget.initial == null ? '' : formatCop(widget.initial!).substring(1));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [CopInputFormatter()],
        decoration: const InputDecoration(labelText: 'Monto al mes', prefixText: '\$ '),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(context, parseCop(_controller.text) ?? 0),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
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
