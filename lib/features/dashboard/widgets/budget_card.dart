import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/budget/budget_providers.dart';
import 'package:gastos_hormiga/features/wizard/profile_prefs.dart';
import 'package:gastos_hormiga/features/wizard/wizard_providers.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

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
    final p = context.palette;

    if (!o.hasBudgets && hormiga == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: wizard == WizardState.pending
            ? _WelcomeCard(
                onStart: onOpenWizard,
                onSkip: () => ProfilePrefs.skipWizard(ref.read(reposProvider).settings),
              )
            : Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: IconBadge(Icons.donut_large_outlined, color: context.colors.primary),
                  title: const Text('Ponle topes a tu mes'),
                  subtitle: const Text('Define cuánto quieres gastar por categoría y en antojos'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onOpenBudget,
                ),
              ),
      );
    }

    final ratio = o.limit == 0 ? 0.0 : o.spent / o.limit;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: InkWell(
          onTap: onOpenBudget,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (o.hasFlexible) ...[
                  Row(children: [
                    Expanded(child: Text('Presupuesto', style: context.text.titleMedium)),
                    const SizedBox(width: 12),
                    Text(
                      '${formatCop(o.spent)} / ${formatCop(o.limit)}',
                      style: context.text.bodyMedium?.copyWith(color: p.muted, fontFeatures: tabularFigures),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  BudgetBar(ratio: ratio),
                  const SizedBox(height: 8),
                  Text(
                    o.remaining < 0
                        ? 'Te pasaste por ${formatCop(-o.remaining)}'
                        : o.daysLeft > 0
                            ? 'Te quedan ${formatCop(o.remaining)}: ${formatCop(o.perDay)} al día por ${o.daysLeft} días'
                            : 'Sobraron ${formatCop(o.remaining)}',
                    style: context.text.bodySmall?.copyWith(color: o.remaining < 0 ? p.danger : p.muted),
                  ),
                ],
                if (o.hasFixed) ...[
                  if (o.hasFlexible) const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.lock_outline_rounded, size: 18, color: p.chartFijo),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Fijos', style: context.text.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          o.fixedPending == 0 ? 'Todo pagado ✅' : 'Por pagar este mes: ${formatCop(o.fixedPending)}',
                          style: context.text.bodySmall?.copyWith(color: p.muted, fontFeatures: tabularFigures),
                        ),
                      ]),
                    ),
                  ]),
                ],
                if (hormiga != null) ...[
                  if (o.hasBudgets) const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
                  Row(children: [
                    Icon(Icons.local_cafe_outlined, size: 18, color: p.hormiga),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Antojos', style: context.text.titleSmall)),
                    const SizedBox(width: 12),
                    Text(
                      '${formatCop(hormiga.spent)} / ${formatCop(hormiga.limit)}',
                      style: context.text.bodyMedium?.copyWith(color: p.muted, fontFeatures: tabularFigures),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  BudgetBar(ratio: hormiga.ratio, height: 6),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.onStart, required this.onSkip});
  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Card(
      color: c.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('✨ Arma tu presupuesto en 2 minutos',
                style: context.text.titleMedium?.copyWith(color: c.onPrimaryContainer)),
            const SizedBox(height: 4),
            Text('Te hacemos unas preguntas y armamos topes a tu medida.',
                style: context.text.bodyMedium?.copyWith(color: c.onPrimaryContainer.withValues(alpha: 0.8))),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: onSkip, child: const Text('Ahora no')),
                const SizedBox(width: 8),
                FilledButton(onPressed: onStart, child: const Text('Empezar')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
