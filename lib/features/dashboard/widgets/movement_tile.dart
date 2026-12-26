import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/shared/category_style.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// Una fila del historial: gasto, ingreso o transferencia.
class MovementTile extends ConsumerWidget {
  const MovementTile({super.key, required this.movement, required this.onTap});
  final Movement movement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = movement;
    final p = context.palette;
    final accounts = ref.watch(allAccountsProvider).value ?? const {};
    final cuenta = accounts[m.accountId]?.name ?? '?';
    final fecha = formatDate(m.date);
    final amountStyle = context.text.titleSmall;

    final (Widget leading, Widget title, String subtitle, Widget amount) = switch (m.kind) {
      MovementKind.expense => () {
          final cat = (ref.watch(allCategoriesProvider).value ?? const {})[m.categoryId];
          return (
            IconBadge(cat == null ? Icons.local_offer_outlined : iconFor(cat.icon),
                color: cat == null ? p.muted : Color(cat.color)),
            Row(children: [
              Flexible(child: Text(m.title, overflow: TextOverflow.ellipsis)),
              if (m.expenseType == ExpenseType.hormiga)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(Icons.local_cafe_outlined, size: 14, color: p.hormiga),
                ),
            ]),
            '${cat?.name ?? 'Sin categoría'} • $cuenta • $fecha',
            AmountText(m.amount, prefix: '-', style: amountStyle, color: p.expense),
          );
        }(),
      MovementKind.income => () {
          final nomina = m.incomeKind == IncomeKind.nomina;
          final origen = nomina ? 'Nómina' : 'Extra';
          return (
            IconBadge(nomina ? Icons.work_outline_rounded : Icons.bolt_rounded, color: p.income),
            Text(m.title.isEmpty ? origen : m.title),
            '$origen • $cuenta • $fecha',
            AmountText(m.amount, prefix: '+', style: amountStyle, color: p.income),
          );
        }(),
      MovementKind.transfer => (
          IconBadge(Icons.swap_horiz_rounded, color: context.colors.primary),
          Text(m.title.isEmpty ? 'Transferencia' : m.title),
          '$cuenta → ${accounts[m.toAccountId]?.name ?? '?'} • $fecha',
          AmountText(m.amount, style: amountStyle),
        ),
    };

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: leading,
      title: DefaultTextStyle.merge(style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w500), child: title),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: amount,
    );
  }
}
