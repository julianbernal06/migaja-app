import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/shared/category_style.dart';
import 'package:gastos_hormiga/shared/theme.dart';

/// Una fila del historial: gasto, ingreso o transferencia.
class MovementTile extends ConsumerWidget {
  const MovementTile({super.key, required this.movement, required this.onTap});
  final Movement movement;
  final VoidCallback onTap;

  static const _amountStyle = TextStyle(fontWeight: FontWeight.bold, fontSize: 16);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = movement;
    final accounts = ref.watch(allAccountsProvider).value ?? const {};
    final cuenta = accounts[m.accountId]?.name ?? '?';
    final fecha = formatDate(m.date);

    switch (m.kind) {
      case MovementKind.expense:
        final cat = (ref.watch(allCategoriesProvider).value ?? const {})[m.categoryId];
        final color = cat == null ? Colors.blueGrey : Color(cat.color);
        return ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(cat == null ? Icons.local_offer : iconFor(cat.icon), color: color),
          ),
          title: Row(children: [
            Flexible(child: Text(m.title, overflow: TextOverflow.ellipsis)),
            if (m.expenseType == ExpenseType.hormiga)
              const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.hormiga),
              ),
          ]),
          subtitle: Text('${cat?.name ?? 'Sin categoría'} • $cuenta • $fecha'),
          trailing: Text('-${formatCop(m.amount)}', style: _amountStyle.copyWith(color: AppColors.expense)),
        );
      case MovementKind.income:
        final nomina = m.incomeKind == IncomeKind.nomina;
        final origen = nomina ? 'Nómina' : 'Extra';
        return ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: AppColors.income.withValues(alpha: 0.15),
            child: Icon(nomina ? Icons.work : Icons.bolt, color: AppColors.income),
          ),
          title: Text(m.title.isEmpty ? origen : m.title),
          subtitle: Text('$origen • $cuenta • $fecha'),
          trailing: Text('+${formatCop(m.amount)}', style: _amountStyle.copyWith(color: AppColors.income)),
        );
      case MovementKind.transfer:
        final destino = accounts[m.toAccountId]?.name ?? '?';
        return ListTile(
          onTap: onTap,
          leading: const CircleAvatar(child: Icon(Icons.swap_horiz)),
          title: Text(m.title.isEmpty ? 'Transferencia' : m.title),
          subtitle: Text('$cuenta → $destino • $fecha'),
          trailing: Text(formatCop(m.amount), style: _amountStyle),
        );
    }
  }
}
