import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/shared/theme.dart';

/// "Entró / Gastado" del mes.
class MonthSummaryRow extends StatelessWidget {
  const MonthSummaryRow({super.key, required this.summary});
  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    Widget dato(String label, int valor, Color color, String detalle) => Expanded(
          child: Column(
            children: [
              Text(label, style: const TextStyle(color: AppColors.muted)),
              Text(formatCop(valor), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
              Text(detalle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          dato('Entró', summary.ingresos, AppColors.income,
              'Nómina ${formatCop(summary.nomina)} • Extra ${formatCop(summary.extra)}'),
          dato('Gastado', summary.gastado, AppColors.expense, 'Hormiga ${formatCop(summary.hormiga)}'),
        ],
      ),
    );
  }
}

/// Torta de gastos por tipo: fijo, variable y hormiga.
class ExpenseTypeChart extends StatelessWidget {
  const ExpenseTypeChart({super.key, required this.summary});
  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    if (summary.gastado == 0) {
      return const Center(child: Text('Sin gastos este mes', style: TextStyle(color: AppColors.muted)));
    }
    return PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 28,
        sections: [
          if (summary.fijo > 0)
            PieChartSectionData(value: summary.fijo.toDouble(), color: Colors.blueGrey, title: 'Fijo', radius: 34),
          if (summary.variable > 0)
            PieChartSectionData(value: summary.variable.toDouble(), color: Colors.grey, title: 'Var', radius: 34),
          if (summary.hormiga > 0)
            PieChartSectionData(value: summary.hormiga.toDouble(), color: AppColors.mint, title: 'Hormiga', radius: 44),
        ],
      ),
    );
  }
}
