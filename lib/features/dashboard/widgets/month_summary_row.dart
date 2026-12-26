import 'package:fl_chart/fl_chart.dart';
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

/// Dona de gastos por tipo (fijo, variable, hormiga) con su leyenda.
class ExpenseTypeChart extends StatelessWidget {
  const ExpenseTypeChart({super.key, required this.summary});
  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Sin gastos no hay nada que graficar; el historial ya muestra el mensaje.
    if (summary.gastado == 0) return const SizedBox.shrink();
    final partes = [
      ('Fijo', summary.fijo, p.chartFijo),
      ('Variable', summary.variable, p.chartVariable),
      ('Hormiga', summary.hormiga, p.chartHormiga),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 104,
              height: 104,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 34,
                  startDegreeOffset: -90,
                  sections: [
                    for (final (_, valor, color) in partes)
                      if (valor > 0) PieChartSectionData(value: valor.toDouble(), color: color, showTitle: false, radius: 16),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (label, valor, color) in partes) ...[
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(label, style: context.text.bodyMedium)),
                        Text(
                          '${(valor * 100 / summary.gastado).round()}%',
                          style: context.text.bodyMedium?.copyWith(color: p.muted, fontFeatures: tabularFigures),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
