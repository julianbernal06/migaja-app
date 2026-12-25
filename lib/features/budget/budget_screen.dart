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

    return Scaffold(
      appBar: AppBar(
        title: Text('Presupuesto de ${meses[month.month - 1]}'),
        backgroundColor: AppColors.mint,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (overview.hasBudgets) _Resumen(overview: overview),
          const _Seccion('Tope de antojos'),
          hormiga != null
              ? _BudgetTile(
                  status: hormiga,
                  icon: Icons.warning_amber_rounded,
                  color: Colors.orange,
                  name: 'Gastos hormiga',
                  onTap: () => _editar(context, ref, expenseType: ExpenseType.hormiga, actual: hormiga.limit, nombre: 'gastos hormiga'),
                )
              : ListTile(
                  leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                  title: const Text('Gastos hormiga'),
                  subtitle: Text('Sin tope • llevas ${formatCop(hormigaGastado)}'),
                  trailing: const Icon(Icons.add),
                  onTap: () => _editar(context, ref, expenseType: ExpenseType.hormiga, nombre: 'gastos hormiga'),
                ),
          const _Seccion('Por categoría'),
          for (final s in conTope)
            _BudgetTile(
              status: s,
              icon: iconFor(s.category?.icon ?? 'otro'),
              color: Color(s.category?.color ?? 0xFF78909C),
              name: s.category?.name ?? 'Categoría',
              onTap: () => _editar(context, ref, categoryId: s.budget.categoryId, actual: s.limit, nombre: s.category?.name ?? ''),
            ),
          if (sinTope.isNotEmpty) ...[
            const _Seccion('Sin tope'),
            for (final c in sinTope)
              ListTile(
                leading: Icon(iconFor(c.icon), color: Color(c.color)),
                title: Text(c.name),
                trailing: const Icon(Icons.add),
                onTap: () => _editar(context, ref, categoryId: c.id, nombre: c.name),
              ),
          ],
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Los topes se repiten cada mes. El de antojos cuenta todo gasto marcado como Hormiga, '
              'sea de la categoría que sea.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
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
    final ratio = overview.limit == 0 ? 0.0 : overview.spent / overview.limit;
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${formatCop(overview.spent)} de ${formatCop(overview.limit)}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: ratio.clamp(0, 1),
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: budgetColor(ratio),
            ),
            const SizedBox(height: 8),
            Text(overview.remaining >= 0
                ? 'Te quedan ${formatCop(overview.remaining)}'
                    '${overview.daysLeft > 0 ? ' para ${overview.daysLeft} días (${formatCop(overview.perDay)} al día)' : ''}'
                : 'Te pasaste por ${formatCop(-overview.remaining)}'),
          ],
        ),
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );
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
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: color),
      title: Row(
        children: [
          Expanded(child: Text(name)),
          Text('${formatCop(s.spent)} / ${formatCop(s.limit)}', style: const TextStyle(fontSize: 13)),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(
              value: s.ratio.clamp(0, 1),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: budgetColor(s.ratio),
            ),
            const SizedBox(height: 4),
            Text(s.remaining >= 0 ? 'Quedan ${formatCop(s.remaining)}' : 'Te pasaste por ${formatCop(-s.remaining)}'),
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
      actions: [
        if (widget.actual != null)
          TextButton(
            onPressed: () => Navigator.pop(context, 0),
            child: const Text('Quitar tope', style: TextStyle(color: Colors.red)),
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
