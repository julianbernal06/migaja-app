import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/features/review/month_review.dart';
import 'package:gastos_hormiga/features/review/review_prefs.dart';
import 'package:gastos_hormiga/features/review/review_providers.dart';
import 'package:gastos_hormiga/shared/category_style.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// Cierre de mes: cómo te fue contra tus topes y qué ajustar.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.month});
  final DateTime month;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  /// Índices de sugerencias que NO se van a aplicar (todas van por defecto).
  final _descartadas = <int>{};
  bool _saving = false;

  Future<void> _finish(List<Suggestion> aplicables) async {
    setState(() => _saving = true);
    final repo = ref.read(reposProvider);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final elegidas = [
      for (var i = 0; i < aplicables.length; i++)
        if (!_descartadas.contains(i)) aplicables[i],
    ];
    final ok = await guardOk(
      messenger,
      () => repo.transaction(() async {
        for (final s in elegidas) {
          await repo.budgets.set(categoryId: s.categoryId, expenseType: s.expenseType, amount: s.proposed);
        }
        await ReviewPrefs.markDone(repo.settings, widget.month);
      }),
    );
    if (!ok) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    navigator.pop();
    messenger.showSnackBar(SnackBar(
      content: Text(elegidas.isEmpty ? 'Cierre listo ✅' : 'Listo: ajustamos ${elegidas.length} topes para este mes ✅'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(monthReviewProvider(widget.month));
    final mes = meses[widget.month.month - 1];
    final p = context.palette;
    final c = context.colors;
    // Las que cambian algo se pueden aplicar; las que mantienen el tope son consejos.
    final aplicables = r.suggestions.where((s) => s.proposed != s.current).toList();
    final consejos = r.suggestions.where((s) => s.proposed == s.current).toList();

    return Scaffold(
      appBar: AppBar(title: Text('Cierre de $mes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Card(
            color: c.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(r.headline, style: context.text.titleLarge?.copyWith(color: c.onPrimaryContainer)),
            ),
          ),
          if (r.hasData) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Expanded(child: StatBlock(label: 'Entró', amount: r.summary.ingresos, color: p.income)),
                  Expanded(child: StatBlock(label: 'Gastaste', amount: r.summary.gastado, color: p.expense)),
                  Expanded(
                    child: StatBlock(
                      label: r.balance >= 0 ? 'Te quedó' : 'Faltó',
                      amount: r.balance.abs(),
                      color: r.balance >= 0 ? c.primary : p.danger,
                    ),
                  ),
                ]),
              ),
            ),
          ],
          if (r.lines.isNotEmpty) ...[
            const SectionHeader('Tus topes', padding: EdgeInsets.fromLTRB(4, 24, 4, 8)),
            Card(
              child: Column(children: [
                for (final (i, l) in r.lines.indexed) ...[
                  if (i > 0) const Divider(indent: 56),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Row(children: [
                      SizedBox(width: 28, child: Text(_emoji(l.verdict), style: const TextStyle(fontSize: 18))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(l.name, style: context.text.titleSmall)),
                            const SizedBox(width: 12),
                            Text(
                              '${formatCop(l.status.spent)} / ${formatCop(l.status.limit)}',
                              style: context.text.bodySmall?.copyWith(color: p.muted, fontFeatures: tabularFigures),
                            ),
                          ]),
                          const SizedBox(height: 8),
                          BudgetBar(ratio: l.status.ratio, height: 6),
                        ]),
                      ),
                    ]),
                  ),
                ],
              ]),
            ),
          ],
          if (r.topAntojos.isNotEmpty) ...[
            const SectionHeader('Tus antojos estrella', padding: EdgeInsets.fromLTRB(4, 24, 4, 8)),
            Card(
              child: Column(children: [
                for (final (i, a) in r.topAntojos.indexed)
                  ListTile(
                    leading: Text(['🥇', '🥈', '🥉'][i], style: const TextStyle(fontSize: 24)),
                    title: Text(a.title.isEmpty ? 'Sin descripción' : a.title),
                    subtitle: Text('${a.count} ${a.count == 1 ? 'vez' : 'veces'}'),
                    trailing: AmountText(a.total, style: context.text.titleSmall),
                  ),
              ]),
            ),
          ],
          if (aplicables.isNotEmpty) ...[
            const SectionHeader('Ajustes sugeridos para este mes', padding: EdgeInsets.fromLTRB(4, 24, 4, 8)),
            Card(
              child: Column(children: [
                for (final (i, s) in aplicables.indexed) ...[
                  if (i > 0) const Divider(indent: 72),
                  CheckboxListTile(
                    value: !_descartadas.contains(i),
                    onChanged: (on) => setState(() => on == true ? _descartadas.remove(i) : _descartadas.add(i)),
                    secondary: IconBadge(iconFor(_iconoDe(s)), color: c.primary),
                    title: Text(s.current == null
                        ? '${s.name}: poner tope de ${formatCop(s.proposed)}'
                        : '${s.name}: ${formatCop(s.current!)} → ${formatCop(s.proposed)}'),
                    subtitle: Text(s.reason),
                  ),
                ],
              ]),
            ),
          ],
          for (final s in consejos) ...[
            const SizedBox(height: 12),
            InfoBanner(
              color: p.hormiga,
              leading: const Text('🐜', style: TextStyle(fontSize: 20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name, style: context.text.titleSmall),
                const SizedBox(height: 2),
                Text(s.reason),
              ]),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            style: primaryButtonStyle,
            onPressed: _saving ? null : () => _finish(aplicables),
            child: Text(aplicables.isEmpty ? 'Listo' : 'Aplicar ${aplicables.length - _descartadas.length} ajustes'),
          ),
          const SizedBox(height: 12),
          Text(
            'Se compara contra tus topes actuales.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: p.muted),
          ),
        ],
      ),
    );
  }

  String _iconoDe(Suggestion s) {
    if (s.categoryId == null) return 'cafe';
    return ref.read(allCategoriesProvider).value?[s.categoryId]?.icon ?? 'otro';
  }
}

String _emoji(Verdict v) => switch (v) {
      Verdict.sobrado => '🟢',
      Verdict.bien => '✅',
      Verdict.justo => '🟡',
      Verdict.pasado => '🔴',
    };
