import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/movements/movement_form.dart';
import 'package:gastos_hormiga/shared/dialogs.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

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
    final p = context.palette;
    return SheetBody(
      title: 'Mis Cuentas',
      children: [
        if (accounts.isEmpty)
          const EmptyState(icon: Icons.account_balance_wallet_outlined, message: 'No hay cuentas creadas aún.')
        else
          Card(
            child: Column(
              children: [
                for (final (i, cuenta) in accounts.indexed) ...[
                  if (i > 0) const Divider(indent: 72),
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 16, right: 4, top: 4, bottom: 4),
                    leading: IconBadge(
                      cuenta.reserved ? Icons.savings_outlined : Icons.account_balance_outlined,
                      color: cuenta.reserved ? p.income : context.colors.primary,
                    ),
                    title: Text(cuenta.reserved ? '${cuenta.name} · apartado' : cuenta.name, style: context.text.titleSmall),
                    onTap: () => showDialog<void>(context: context, builder: (_) => _AccountTypeDialog(account: cuenta)),
                    subtitle: Text(
                      'Saldo: ${formatCop(balances[cuenta.id] ?? 0)}',
                      style: context.text.bodySmall?.copyWith(color: p.muted, fontFeatures: tabularFigures),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(Icons.add_circle_outline_rounded, color: p.income),
                          tooltip: 'Agregar dinero',
                          onPressed: () {
                            Navigator.pop(context);
                            showMovementForm(rootContext, initialKind: MovementKind.income, initialAccountId: cuenta.id);
                          },
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline_rounded, color: p.danger),
                          tooltip: 'Quitar cuenta',
                          onPressed: () => _quitar(context, ref, cuenta, balances[cuenta.id] ?? 0),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: primaryButtonStyle,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Crear Nueva Cuenta'),
          onPressed: () => showDialog<void>(context: context, builder: (_) => const _NewAccountDialog()),
        ),
      ],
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
  bool _reserved = false;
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
    final ok = await guardOk(ScaffoldMessenger.of(context), () => repo.accounts.add(name, parseCop(_balance.text) ?? 0, reserved: _reserved));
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
          fieldGap,
          TextField(
            controller: _balance,
            keyboardType: TextInputType.number,
            inputFormatters: [CopInputFormatter()],
            decoration: const InputDecoration(labelText: 'Saldo inicial', prefixText: '\$ '),
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.only(top: 8),
            title: const Text('Es para apartar o ahorrar'),
            subtitle: const Text('Su plata no cuenta como disponible para el día a día.'),
            value: _reserved,
            onChanged: (v) => setState(() => _reserved = v),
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

/// Marca o desmarca una cuenta como de apartado o ahorro.
class _AccountTypeDialog extends ConsumerWidget {
  const _AccountTypeDialog({required this.account});
  final Account account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Se lee la versión actual de la cuenta para que el interruptor se mueva.
    final actual = (ref.watch(accountsProvider).value ?? const <Account>[])
            .where((a) => a.id == account.id)
            .firstOrNull ??
        account;
    return AlertDialog(
      title: Text(actual.name),
      content: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Cuenta de apartado o ahorro'),
        subtitle: const Text('Su plata se muestra aparte y no cuenta como disponible para el día a día.'),
        value: actual.reserved,
        onChanged: (v) => guardOk(ScaffoldMessenger.of(context), () => ref.read(reposProvider).accounts.setReserved(actual.id, v)),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Listo'))],
    );
  }
}
