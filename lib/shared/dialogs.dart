import 'package:flutter/material.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/shared/theme.dart';

/// Muestra un comentario gracioso abajo de la pantalla.
void showRoast(ScaffoldMessengerState messenger, String text) {
  messenger.clearSnackBars();
  messenger.showSnackBar(SnackBar(
    content: Text(text, style: const TextStyle(fontSize: 15, height: 1.3)),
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
  late final _controller = TextEditingController(text: widget.initial == null ? '' : formatCopDigits(widget.initial!));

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

/// Pide confirmación para una acción destructiva.
Future<bool> confirm(BuildContext context, {required String title, required String message, required String action}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: dialogContext.palette.danger,
            foregroundColor: dialogContext.colors.surface,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}
