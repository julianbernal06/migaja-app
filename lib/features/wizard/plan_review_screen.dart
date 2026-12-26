import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/features/wizard/budget_planner.dart';
import 'package:gastos_hormiga/features/wizard/budget_profile.dart';
import 'package:gastos_hormiga/features/wizard/plan_applier.dart';
import 'package:gastos_hormiga/shared/category_style.dart';
import 'package:gastos_hormiga/shared/dialogs.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// Muestra el plan propuesto, deja ajustar montos y lo aplica.
class PlanReviewScreen extends ConsumerStatefulWidget {
  const PlanReviewScreen({super.key, required this.plan, required this.profile, this.mainAccount});
  final BudgetPlan plan;
  final BudgetProfile profile;
  final (String, int)? mainAccount;

  @override
  ConsumerState<PlanReviewScreen> createState() => _PlanReviewScreenState();
}

class _PlanReviewScreenState extends ConsumerState<PlanReviewScreen> {
  /// Apartados y ahorro para los que se crea una cuenta (todos por defecto).
  late final Set<String> _accounts = {
    for (final l in widget.plan.lines)
      if (l.kind == LineKind.apartado || l.kind == LineKind.ahorro) l.name,
  };
  bool _saving = false;

  BudgetPlan get plan => widget.plan;

  Future<void> _edit(PlanLine line) async {
    final v = await askAmount(context, title: line.name, initial: line.amount);
    if (v == null) return;
    setState(() => line.amount = v);
  }

  Future<void> _apply() async {
    setState(() => _saving = true);
    final repo = ref.read(reposProvider);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Una línea en $0 no crea tope.
    final limpio = BudgetPlan(
      salary: plan.salary,
      lines: plan.lines.where((l) => l.amount > 0).toList(),
      warnings: plan.warnings,
      extrasAdvice: plan.extrasAdvice,
    );
    final ok = await guardOk(
      messenger,
      () => applyPlan(repo, limpio, widget.profile, accountsToCreate: _accounts, mainAccount: widget.mainAccount),
    );
    if (!ok) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    navigator.popUntil((r) => r.isFirst);
    messenger.showSnackBar(const SnackBar(content: Text('¡Listo! Tu presupuesto está activo 🎉')));
  }

  @override
  Widget build(BuildContext context) {
    final libre = plan.salary - plan.assigned;
    final p = context.palette;
    final apartables = plan.lines.where((l) => l.kind == LineKind.apartado || l.kind == LineKind.ahorro).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Tu plan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nómina: ${formatCop(plan.salary)}',
                      style: context.text.headlineSmall?.copyWith(fontFeatures: tabularFigures)),
                  const SizedBox(height: 14),
                  _Barra(plan: plan),
                  const SizedBox(height: 12),
                  Text(
                    libre == 0
                        ? 'Cada peso tiene un trabajo ✅'
                        : libre > 0
                            ? 'Sin asignar: ${formatCop(libre)}'
                            : 'Te pasaste por ${formatCop(-libre)}: baja algún monto',
                    style: context.text.bodyMedium?.copyWith(color: libre < 0 ? p.danger : p.muted),
                  ),
                ],
              ),
            ),
          ),
          for (final w in plan.warnings) ...[
            const SizedBox(height: 12),
            InfoBanner(color: p.warning, icon: Icons.warning_amber_rounded, child: Text(w)),
          ],
          for (final (group, titulo) in const [
            (PlanGroup.fijos, '🔒 Fijos'),
            (PlanGroup.flexibles, '🎯 Flexibles'),
            (PlanGroup.ahorro, '💰 Ahorro'),
          ])
            if (plan.group(group).isNotEmpty) ...[
              SectionHeader(
                titulo,
                padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
                trailing: AmountText(plan.total(group), style: context.text.titleSmall, color: p.muted),
              ),
              Card(
                child: Column(children: [
                  for (final (i, line) in plan.group(group).indexed) ...[
                    if (i > 0) const Divider(indent: 72),
                    _LineTile(line: line, onTap: () => _edit(line)),
                  ],
                ]),
              ),
            ],
          const SizedBox(height: 16),
          InfoBanner(color: p.income, icon: Icons.bolt_rounded, child: Text(plan.extrasAdvice)),
          if (apartables.isNotEmpty) ...[
            const SectionHeader('Cuentas para apartar', padding: EdgeInsets.fromLTRB(4, 24, 4, 4)),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text('Cada mes pasa esa plata a su cuenta con "Mover". Así no la gastas sin querer.',
                  style: context.text.bodySmall?.copyWith(color: p.muted)),
            ),
            Card(
              child: Column(children: [
                for (final l in apartables)
                  CheckboxListTile(
                    value: _accounts.contains(l.name),
                    title: Text('Crear cuenta "${l.name}"'),
                    onChanged: (on) => setState(() => on == true ? _accounts.add(l.name) : _accounts.remove(l.name)),
                  ),
              ]),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
            child: Text('~ = estimado porque dijiste "no sé". Toca cualquier monto para cambiarlo.',
                style: context.text.bodySmall?.copyWith(color: p.muted)),
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: primaryButtonStyle,
            onPressed: _saving ? null : _apply,
            child: Text(_saving ? 'Guardando…' : 'Aplicar presupuesto'),
          ),
        ],
      ),
    );
  }
}

/// Barra que muestra cómo se reparte la nómina entre fijos, flexibles y ahorro.
class _Barra extends StatelessWidget {
  const _Barra({required this.plan});
  final BudgetPlan plan;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = plan.salary <= 0 ? 1 : plan.salary;
    final partes = [
      ('Fijos', plan.total(PlanGroup.fijos), p.chartFijo),
      ('Flexibles', plan.total(PlanGroup.flexibles), p.hormiga),
      ('Ahorro', plan.total(PlanGroup.ahorro), p.income),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 12,
            child: Row(children: [
              // flex mínimo 1: con 0 la parte se dibujaría con ancho infinito
              for (final (_, v, c) in partes)
                if (v > 0) Expanded(flex: (v * 1000 ~/ total).clamp(1, 1000), child: Container(color: c)),
              if (plan.assigned < plan.salary)
                Expanded(
                  flex: ((plan.salary - plan.assigned) * 1000 ~/ total).clamp(1, 1000),
                  child: Container(color: p.track),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 16, runSpacing: 4, children: [
          for (final (label, v, c) in partes)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 6),
              Text('$label ${(v * 100 / total).round()}%', style: context.text.bodySmall?.copyWith(color: p.muted)),
            ]),
        ]),
      ],
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({required this.line, required this.onTap});
  final PlanLine line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final etiqueta = switch (line.kind) {
      LineKind.apartado => ' · apartar',
      LineKind.hormigaCap => ' · tope',
      _ => '',
    };
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: IconBadge(iconFor(line.icon), color: Color(line.color)),
      title: Row(children: [
        Expanded(child: Text('${line.name}$etiqueta', style: context.text.titleSmall)),
        const SizedBox(width: 12),
        Text(
          '${line.estimated ? '~' : ''}${formatCop(line.amount)}',
          style: context.text.titleSmall?.copyWith(fontFeatures: tabularFigures),
        ),
      ]),
      subtitle: Padding(padding: const EdgeInsets.only(top: 2), child: Text(line.reason)),
    );
  }
}
