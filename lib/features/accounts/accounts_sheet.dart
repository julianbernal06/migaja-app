import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/movements/movement_form.dart';
import 'package:gastos_hormiga/shared/dialogs.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';

/// Lista de cuentas. [rootContext] es el del dashboard: se usa para abrir
/// otras hojas después de cerrar esta.
Future<void> showAccountsManager(BuildContext rootContext) {
  return showModalBottomSheet(
    context: rootContext,
    isScrollControlled: true,
    builder: (_) => _AccountsSheet(rootContext: rootContext),
  );
}

class _AccountsSheet extends ConsumerWidget {
  const _AccountsSheet({required this.rootContext});
  final BuildContext rootContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final balances = ref.watch(balancesProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Mis Cuentas', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (accounts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No hay cuentas creadas aún.', style: TextStyle(color: Colors.grey)),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final cuenta in accounts)
                      Card(
                        elevation: 1,
                        child: ListTile(
                          leading: const Icon(Icons.account_balance, color: Colors.blueGrey),
                          title: Text(cuenta.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Saldo: ${formatCop(balances[cuenta.id] ?? 0)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.add_circle, color: Colors.green),
                                tooltip: 'Agregar dinero',
                                onPressed: () {
                                  Navigator.pop(context);
                                  showMovementForm(rootContext, initialKind: MovementKind.income, initialAccountId: cuenta.id);
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.redAccent),
                                tooltip: 'Quitar cuenta',
                                onPressed: () => _quitar(context, ref, cuenta, balances[cuenta.id] ?? 0),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const Divider(height: 30),
            ElevatedButton.icon(
              style: primaryButtonStyle,
              icon: const Icon(Icons.add, color: Colors.black87),
              label: const Text('Crear Nueva Cuenta', style: TextStyle(color: Colors.black87)),
              onPressed: () => showDialog<void>(context: context, builder: (_) => const _NewAccountDialog()),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _quitar(BuildContext context, WidgetRef ref, Account cuenta, int saldo) async {
    final repo = ref.read(reposProvider);
    final ok = await confirm(
      context,
      title: '¿Quitar "${cuenta.name}"?',
      message: 'Los movimientos de esta cuenta se conservan en el historial.'
          '${saldo != 0 ? '\n\nOjo: todavía tiene ${formatCop(saldo)}, que dejará de sumar a tu saldo total.' : ''}',
      action: 'Quitar',
    );
    if (ok && context.mounted) await guardOk(ScaffoldMessenger.of(context), () => repo.accounts.remove(cuenta.id));
  }
}

class _NewAccountDialog extends ConsumerStatefulWidget {
  const _NewAccountDialog();

  @override
  ConsumerState<_NewAccountDialog> createState() => _NewAccountDialogState();
}

class _NewAccountDialogState extends ConsumerState<_NewAccountDialog> {
  final _name = TextEditingController();
  final _balance = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Escribe un nombre');
      return;
    }
    final repo = ref.read(reposProvider);
    final navigator = Navigator.of(context);
    final ok = await guardOk(ScaffoldMessenger.of(context), () => repo.accounts.add(name, parseCop(_balance.text) ?? 0));
    if (ok) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nueva cuenta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Nombre (ej. Nequi)', errorText: _error),
          ),
          TextField(
            controller: _balance,
            keyboardType: TextInputType.number,
            inputFormatters: [CopInputFormatter()],
            decoration: const InputDecoration(labelText: 'Saldo inicial', prefixText: '\$ '),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: const Text('Crear')),
      ],
    );
  }
}
