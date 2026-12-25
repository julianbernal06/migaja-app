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
    // Las que cambian algo se pueden aplicar; las que mantienen el tope son consejos.
    final aplicables = r.suggestions.where((s) => s.proposed != s.current).toList();
    final consejos = r.suggestions.where((s) => s.proposed == s.current).toList();

    return Scaffold(
      appBar: AppBar(title: Text('Cierre de $mes'), backgroundColor: AppColors.mint),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            color: AppColors.mint.withValues(alpha: 0.4),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(r.headline, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ),
          if (r.hasData)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                _Dato('Entró', r.summary.ingresos, Colors.green.shade700),
                _Dato('Gastaste', r.summary.gastado, Colors.red.shade700),
                _Dato(r.balance >= 0 ? 'Te quedó' : 'Faltó', r.balance.abs(), r.balance >= 0 ? Colors.teal : Colors.red),
              ]),
            ),
          if (r.lines.isNotEmpty) ...[
            const _Titulo('Tus topes'),
            for (final l in r.lines)
              ListTile(
                leading: Text(_emoji(l.verdict), style: const TextStyle(fontSize: 22)),
                title: Row(children: [
                  Expanded(child: Text(l.name)),
                  Text('${formatCop(l.status.spent)} / ${formatCop(l.status.limit)}', style: const TextStyle(fontSize: 13)),
                ]),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: LinearProgressIndicator(
                    value: l.status.ratio.clamp(0, 1),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    color: budgetColor(l.status.ratio),
                  ),
                ),
              ),
          ],
          if (r.topAntojos.isNotEmpty) ...[
            const _Titulo('Tus antojos estrella'),
            for (final (i, a) in r.topAntojos.indexed)
              ListTile(
                leading: Text(['🥇', '🥈', '🥉'][i], style: const TextStyle(fontSize: 22)),
                title: Text(a.title.isEmpty ? 'Sin descripción' : a.title),
                subtitle: Text('${a.count} ${a.count == 1 ? 'vez' : 'veces'}'),
                trailing: Text(formatCop(a.total), style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
          ],
          if (aplicables.isNotEmpty) ...[
            const _Titulo('Ajustes sugeridos para este mes'),
            for (final (i, s) in aplicables.indexed)
              CheckboxListTile(
                value: !_descartadas.contains(i),
                onChanged: (on) => setState(() => on == true ? _descartadas.remove(i) : _descartadas.add(i)),
                secondary: Icon(iconFor(_iconoDe(s)), color: Colors.blueGrey),
                title: Text(s.current == null
                    ? '${s.name}: poner tope de ${formatCop(s.proposed)}'
                    : '${s.name}: ${formatCop(s.current!)} → ${formatCop(s.proposed)}'),
                subtitle: Text(s.reason),
              ),
          ],
          for (final s in consejos)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              color: Colors.orange.shade50,
              child: ListTile(
                leading: const Text('🐜', style: TextStyle(fontSize: 22)),
                title: Text(s.name),
                subtitle: Text(s.reason),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              style: primaryButtonStyle,
              onPressed: _saving ? null : () => _finish(aplicables),
              child: Text(
                aplicables.isEmpty
                    ? 'Listo'
                    : 'Aplicar ${aplicables.length - _descartadas.length} ajustes',
                style: const TextStyle(color: Colors.black87),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Se compara contra tus topes actuales.', style: TextStyle(color: Colors.grey, fontSize: 12)),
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

class _Dato extends StatelessWidget {
  const _Dato(this.label, this.valor, this.color);
  final String label;
  final int valor;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          FittedBox(
            child: Text(formatCop(valor), style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: color)),
          ),
        ]),
      );
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );
}
