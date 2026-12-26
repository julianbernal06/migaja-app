import 'package:flutter/material.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// "Entró / Gastado" del mes, en dos tarjetas.
class MonthSummaryRow extends StatelessWidget {
  const MonthSummaryRow({super.key, required this.summary});
  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget card(Widget child) => Expanded(
          child: Card(child: Padding(padding: const EdgeInsets.all(16), child: child)),
        );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          card(StatBlock(
            label: 'Entró',
            amount: summary.ingresos,
            color: p.income,
            caption: 'Nómina ${formatCop(summary.nomina)} • Extra ${formatCop(summary.extra)}',
          )),
          const SizedBox(width: 12),
          card(StatBlock(
            label: 'Gastado',
            amount: summary.gastado,
            color: p.expense,
            caption: 'Hormiga ${formatCop(summary.hormiga)}',
          )),
        ],
      ),
    );
  }
}
