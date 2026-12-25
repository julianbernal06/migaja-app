import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/budget/budget_providers.dart';
import 'package:gastos_hormiga/features/wizard/profile_prefs.dart';
import 'package:gastos_hormiga/features/wizard/wizard_providers.dart';
import 'package:gastos_hormiga/shared/theme.dart';

/// Resumen del presupuesto del mes. Si no hay topes, invita al asistente
/// (la primera vez) o a ponerlos a mano.
class BudgetCard extends ConsumerWidget {
  const BudgetCard({super.key, required this.onOpenBudget, required this.onOpenWizard});
  final VoidCallback onOpenBudget;
  final VoidCallback onOpenWizard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(budgetOverviewProvider);
    final hormiga =
        ref.watch(monthBudgetStatusProvider).where((s) => s.budget.expenseType == ExpenseType.hormiga).firstOrNull;
    final wizard = ref.watch(profilePrefsProvider).wizardState;

    if (!o.hasBudgets && hormiga == null) {
      return wizard == WizardState.pending
          ? _WelcomeCard(
              onStart: onOpenWizard,
              onSkip: () => ProfilePrefs.skipWizard(ref.read(reposProvider).settings),
            )
          : Card(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ListTile(
                leading: const Icon(Icons.pie_chart_outline),
                title: const Text('Ponle topes a tu mes'),
                subtitle: const Text('Define cuánto quieres gastar por categoría y en antojos'),
                trailing: const Icon(Icons.chevron_right),
                onTap: onOpenBudget,
              ),
            );
    }

    final ratio = o.limit == 0 ? 0.0 : o.spent / o.limit;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: InkWell(
        onTap: onOpenBudget,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (o.hasBudgets) ...[
                Row(children: [
                  const Expanded(child: Text('Presupuesto', style: TextStyle(fontWeight: FontWeight.bold))),
                  Text('${formatCop(o.spent)} / ${formatCop(o.limit)}'),
                ]),
                const SizedBox(height: 6),
                _Bar(ratio: ratio, height: 8),
                const SizedBox(height: 6),
                Text(
                  o.remaining < 0
                      ? 'Te pasaste por ${formatCop(-o.remaining)}'
                      : o.daysLeft > 0
                          ? 'Te quedan ${formatCop(o.remaining)}: ${formatCop(o.perDay)} al día por ${o.daysLeft} días'
                          : 'Sobraron ${formatCop(o.remaining)}',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
              if (hormiga != null) ...[
                if (o.hasBudgets) const SizedBox(height: 10),
                Row(children: [
                  const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.hormiga),
                  const SizedBox(width: 4),
                  const Expanded(child: Text('Antojos')),
                  Text('${formatCop(hormiga.spent)} / ${formatCop(hormiga.limit)}'),
                ]),
                const SizedBox(height: 4),
                _Bar(ratio: hormiga.ratio, height: 6),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.ratio, required this.height});
  final double ratio;
  final double height;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
        value: ratio.clamp(0, 1),
        minHeight: height,
        borderRadius: BorderRadius.circular(height / 2),
        color: budgetColor(ratio),
      );
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.onStart, required this.onSkip});
  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      color: AppColors.mint.withValues(alpha: 0.5),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('✨ Arma tu presupuesto en 2 minutos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('Te hacemos unas preguntas y armamos topes a tu medida.'),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: onSkip, child: const Text('Ahora no')),
                FilledButton(onPressed: onStart, child: const Text('Empezar')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
