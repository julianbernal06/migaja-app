import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/features/budget/budget_providers.dart';
import 'package:gastos_hormiga/shared/category_style.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// Pantalla con los topes del mes y cómo van.
class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final statuses = ref.watch(monthBudgetStatusProvider);
    final overview = ref.watch(budgetOverviewProvider);
    final categories = ref.watch(categoriesProvider).value ?? const <ExpenseCategory>[];
    final hormiga = statuses.where((s) => s.budget.expenseType == ExpenseType.hormiga).firstOrNull;
    final conTope = statuses.where((s) => !s.isTypeBudget).toList();
    final idsConTope = conTope.map((s) => s.budget.categoryId).toSet();
    final sinTope = categories.where((c) => !idsConTope.contains(c.id)).toList();
    final hormigaGastado = ref
        .watch(monthMovementsProvider)
        .where((m) => m.expenseType == ExpenseType.hormiga)
        .fold(0, (s, m) => s + m.amount);

    final p = context.palette;
    void editarHormiga() => _editar(context, ref,
        expenseType: ExpenseType.hormiga, actual: hormiga?.limit, nombre: 'gastos hormiga');

    return Scaffold(
      appBar: AppBar(title: Text('Presupuesto de ${meses[month.month - 1]}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (overview.hasBudgets) _Resumen(overview: overview),
          const SectionHeader('Tope de antojos', padding: EdgeInsets.fromLTRB(4, 20, 4, 8)),
          Card(
            child: hormiga != null
                ? _BudgetTile(
                    status: hormiga,
                    icon: Icons.local_cafe_outlined,
                    color: p.hormiga,
                    name: 'Gastos hormiga',
                    onTap: editarHormiga,
                  )
                : ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    leading: IconBadge(Icons.local_cafe_outlined, color: p.hormiga),
                    title: const Text('Gastos hormiga'),
                    subtitle: Text('Sin tope • llevas ${formatCop(hormigaGastado)}'),
                    trailing: const Icon(Icons.add_rounded),
                    onTap: editarHormiga,
                  ),
          ),
          if (conTope.isNotEmpty) ...[
            const SectionHeader('Por categoría', padding: EdgeInsets.fromLTRB(4, 24, 4, 8)),
            Card(
              child: Column(children: [
                for (final (i, s) in conTope.indexed) ...[
                  if (i > 0) const Divider(indent: 72),
                  _BudgetTile(
                    status: s,
                    icon: iconFor(s.category?.icon ?? 'otro'),
                    color: Color(s.category?.color ?? 0xFF78909C),
                    name: s.category?.name ?? 'Categoría',
                    onTap: () =>
                        _editar(context, ref, categoryId: s.budget.categoryId, actual: s.limit, nombre: s.category?.name ?? ''),
                  ),
                ],
              ]),
            ),
          ],
          if (sinTope.isNotEmpty) ...[
            const SectionHeader('Sin tope', padding: EdgeInsets.fromLTRB(4, 24, 4, 8)),
            Card(
              child: Column(children: [
                for (final (i, c) in sinTope.indexed) ...[
                  if (i > 0) const Divider(indent: 72),
                  ListTile(
                    leading: IconBadge(iconFor(c.icon), color: Color(c.color)),
                    title: Text(c.name),
                    trailing: const Icon(Icons.add_rounded),
                    onTap: () => _editar(context, ref, categoryId: c.id, nombre: c.name),
                  ),
                ],
              ]),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 0),
            child: Text(
              'Los topes se repiten cada mes. El de antojos cuenta todo gasto marcado como Hormiga, '
              'sea de la categoría que sea.',
              style: context.text.bodySmall?.copyWith(color: p.muted),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editar(BuildContext context, WidgetRef ref,
      {int? categoryId, ExpenseType? expenseType, int? actual, required String nombre}) async {
    final repo = ref.read(reposProvider);
    final nuevo = await showDialog<int>(
      context: context,
      builder: (_) => _BudgetDialog(nombre: nombre, actual: actual),
    );
    if (nuevo == null || !context.mounted) return;
    await guardOk(
      ScaffoldMessenger.of(context),
      () => repo.budgets.set(categoryId: categoryId, expenseType: expenseType, amount: nuevo),
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen({required this.overview});
  final BudgetOverview overview;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ratio = overview.limit == 0 ? 0.0 : overview.spent / overview.limit;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Gastado del presupuesto', style: context.text.labelLarge?.copyWith(color: p.muted)),
            const SizedBox(height: 4),
            Text(
              '${formatCop(overview.spent)} de ${formatCop(overview.limit)}',
              style: context.text.headlineSmall?.copyWith(fontFeatures: tabularFigures),
            ),
            const SizedBox(height: 14),
            BudgetBar(ratio: ratio, height: 10),
            const SizedBox(height: 10),
            Text(
              overview.remaining >= 0
                  ? 'Te quedan ${formatCop(overview.remaining)}'
                      '${overview.daysLeft > 0 ? ' para ${overview.daysLeft} días (${formatCop(overview.perDay)} al día)' : ''}'
                  : 'Te pasaste por ${formatCop(-overview.remaining)}',
              style: context.text.bodyMedium?.copyWith(color: overview.remaining >= 0 ? p.muted : p.danger),
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetTile extends StatelessWidget {
  const _BudgetTile({required this.status, required this.icon, required this.color, required this.name, required this.onTap});
  final BudgetStatus status;
  final IconData icon;
  final Color color;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = status;
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            IconBadge(icon, color: color),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(name, style: context.text.titleSmall)),
                    Text(
                      '${formatCop(s.spent)} / ${formatCop(s.limit)}',
                      style: context.text.bodySmall?.copyWith(color: p.muted, fontFeatures: tabularFigures),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  BudgetBar(ratio: s.ratio, height: 6),
                  const SizedBox(height: 6),
                  Text(
                    s.remaining >= 0 ? 'Quedan ${formatCop(s.remaining)}' : 'Te pasaste por ${formatCop(-s.remaining)}',
                    style: context.text.bodySmall?.copyWith(color: s.remaining >= 0 ? p.muted : p.danger),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pide el monto del tope. Devuelve el monto, 0 para quitarlo, o null si se cancela.
class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.nombre, this.actual});
  final String nombre;
  final int? actual;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final _controller = TextEditingController(text: widget.actual == null ? '' : formatCopDigits(widget.actual!));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Tope mensual: ${widget.nombre}'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [CopInputFormatter()],
        decoration: const InputDecoration(labelText: 'Monto al mes', prefixText: '\$ '),
      ),
      actionsOverflowButtonSpacing: 4,
      actions: [
        if (widget.actual != null)
          TextButton(
            onPressed: () => Navigator.pop(context, 0),
            style: TextButton.styleFrom(foregroundColor: context.palette.danger),
            child: const Text('Quitar tope'),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            final v = parseCop(_controller.text) ?? 0;
            if (v > 0) Navigator.pop(context, v);
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
