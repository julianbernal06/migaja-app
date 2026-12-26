import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/shared/category_style.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// Dona con los gastos del mes por categoría (con sus colores) y la lista
/// completa de categorías, de mayor a menor gasto.
class CategoryChart extends ConsumerWidget {
  const CategoryChart({super.key, required this.movements});

  /// Movimientos del mes (los ingresos y transferencias se ignoran).
  final List<Movement> movements;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partes = spendingByCategory(movements);
    // Sin gastos no hay nada que graficar; el historial ya muestra el mensaje.
    if (partes.isEmpty) return const SizedBox.shrink();

    final categories = ref.watch(allCategoriesProvider).value ?? const {};
    final p = context.palette;
    final total = partes.fold(0, (s, c) => s + c.total);
    Color colorDe(CategorySpending c) => categories[c.categoryId] == null ? p.muted : Color(categories[c.categoryId]!.color);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Gastos por categoría', style: context.text.titleMedium),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sectionsSpace: partes.length > 1 ? 2 : 0,
                      centerSpaceRadius: 52,
                      startDegreeOffset: -90,
                      sections: [
                        for (final c in partes)
                          PieChartSectionData(
                            value: c.total.toDouble(),
                            color: colorDe(c),
                            radius: 32,
                            // En porciones muy pequeñas el número no cabe: se
                            // ve igual en la lista de abajo.
                            showTitle: c.total * 100 / total >= 6,
                            title: '${(c.total * 100 / total).round()}%',
                            titleStyle: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              shadows: [Shadow(color: Colors.black38, blurRadius: 3)],
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Total en el centro de la dona
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    FittedBox(child: AmountText(total, style: context.text.titleMedium)),
                    Text('gastado', style: context.text.bodySmall?.copyWith(color: p.muted)),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final c in partes) ...[
              _LegendRow(
                name: categories[c.categoryId]?.name ?? 'Sin categoría',
                icon: iconFor(categories[c.categoryId]?.icon ?? 'otro'),
                color: colorDe(c),
                amount: c.total,
                percent: c.total * 100 / total,
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.name, required this.icon, required this.color, required this.amount, required this.percent});
  final String name;
  final IconData icon;
  final Color color;
  final int amount;
  final double percent;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    return Row(
      children: [
        // Cuadrito con el mismo color de la porción en la dona.
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
        ),
        const SizedBox(width: 10),
        IconBadge(icon, color: color, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: context.text.bodyMedium, overflow: TextOverflow.ellipsis),
              AmountText(amount, style: context.text.bodySmall, color: muted),
            ],
          ),
        ),
        const SizedBox(width: 12),
        // Una categoría muy pequeña frente al total no debe verse como "0%".
        Text(percent > 0 && percent < 1 ? '<1%' : '${percent.round()}%', style: context.text.titleSmall?.copyWith(fontFeatures: tabularFigures)),
      ],
    );
  }
}
