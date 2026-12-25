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
    return Scaffold(
      appBar: AppBar(title: const Text('Tu plan'), backgroundColor: AppColors.mint),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nómina: ${formatCop(plan.salary)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  _Barra(plan: plan),
                  const SizedBox(height: 8),
                  Text(
                    libre == 0
                        ? 'Cada peso tiene un trabajo ✅'
                        : libre > 0
                            ? 'Sin asignar: ${formatCop(libre)}'
                            : 'Te pasaste por ${formatCop(-libre)}: baja algún monto',
                    style: TextStyle(color: libre < 0 ? Colors.red : null),
                  ),
                ],
              ),
            ),
          ),
          for (final w in plan.warnings)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              color: Colors.orange.shade50,
              child: ListTile(leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange), title: Text(w)),
            ),
          for (final (group, titulo) in const [
            (PlanGroup.fijos, '🔒 Fijos'),
            (PlanGroup.flexibles, '🎯 Flexibles'),
            (PlanGroup.ahorro, '💰 Ahorro'),
          ])
            if (plan.group(group).isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('$titulo  ${formatCop(plan.total(group))}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              for (final line in plan.group(group)) _LineTile(line: line, onTap: () => _edit(line)),
            ],
          Card(
            margin: const EdgeInsets.all(16),
            child: ListTile(leading: const Icon(Icons.bolt, color: Colors.green), title: Text(plan.extrasAdvice)),
          ),
          if (_accounts.isNotEmpty || plan.lines.any((l) => l.kind == LineKind.apartado || l.kind == LineKind.ahorro)) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text('Cuentas para apartar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text('Cada mes pasa esa plata a su cuenta con "Mover". Así no la gastas sin querer.',
                  style: TextStyle(color: Colors.grey)),
            ),
            for (final l in plan.lines.where((l) => l.kind == LineKind.apartado || l.kind == LineKind.ahorro))
              CheckboxListTile(
                value: _accounts.contains(l.name),
                title: Text('Crear cuenta "${l.name}"'),
                onChanged: (on) => setState(() => on == true ? _accounts.add(l.name) : _accounts.remove(l.name)),
              ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('~ = estimado porque dijiste "no sé". Toca cualquier monto para cambiarlo.',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              style: primaryButtonStyle,
              onPressed: _saving ? null : _apply,
              child: Text(_saving ? 'Guardando…' : 'Aplicar presupuesto', style: const TextStyle(color: Colors.black87)),
            ),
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
    final total = plan.salary <= 0 ? 1 : plan.salary;
    final partes = [
      (plan.total(PlanGroup.fijos), Colors.blueGrey),
      (plan.total(PlanGroup.flexibles), Colors.orange),
      (plan.total(PlanGroup.ahorro), Colors.green),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 14,
            child: Row(children: [
              // flex mínimo 1: con 0 la parte se dibujaría con ancho infinito
              for (final (v, c) in partes)
                if (v > 0) Expanded(flex: (v * 1000 ~/ total).clamp(1, 1000), child: Container(color: c)),
              if (plan.assigned < plan.salary)
                Expanded(
                  flex: ((plan.salary - plan.assigned) * 1000 ~/ total).clamp(1, 1000),
                  child: Container(color: Colors.grey.shade300),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 12, children: [
          for (final (label, i) in const [('Fijos', 0), ('Flexibles', 1), ('Ahorro', 2)])
            Text('● $label ${(partes[i].$1 * 100 / total).round()}%', style: TextStyle(color: partes[i].$2, fontSize: 12)),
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
      leading: Icon(iconFor(line.icon), color: Color(line.color)),
      title: Row(children: [
        Expanded(child: Text('${line.name}$etiqueta')),
        Text('${line.estimated ? '~' : ''}${formatCop(line.amount)}', style: const TextStyle(fontWeight: FontWeight.bold)),
      ]),
      subtitle: Text(line.reason, style: const TextStyle(fontSize: 12)),
    );
  }
}
