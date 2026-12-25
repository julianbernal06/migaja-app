import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';

import '../data/category_style.dart';
import '../data/database.dart';
import '../data/repository.dart';
import '../money.dart';
import '../providers.dart';
import 'accounts_sheet.dart';
import 'budget_screen.dart';
import 'categories_sheet.dart';
import 'common.dart';
import 'movement_form.dart';
import 'review_screen.dart';
import 'roast_settings_dialog.dart';
import 'wizard/wizard_screen.dart';
import '../wizard/plan_applier.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  /// Movimientos deslizados para borrar. Se ocultan de inmediato porque
  /// `Dismissible` exige que el elemento salga de la lista en el mismo frame,
  /// y la base de datos avisa del cambio un instante después.
  final _hidden = <int>{};

  @override
  Widget build(BuildContext context) {
    final loading = <AsyncValue<Object>>[
      for (final p in [accountsProvider, movementsProvider, categoriesProvider, budgetsProvider]) ref.watch(p),
      ref.watch(allAccountsProvider),
      ref.watch(allCategoriesProvider),
      ref.watch(settingsProvider),
    ];
    final error = loading.map((a) => a.error).firstWhere((e) => e != null, orElse: () => null);
    if (error != null) {
      return Scaffold(body: Center(child: Text('Error cargando datos: $error')));
    }
    if (loading.any((a) => !a.hasValue)) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final accounts = ref.watch(accountsProvider).requireValue;
    final balances = ref.watch(balancesProvider);
    final month = ref.watch(selectedMonthProvider);
    final monthMovements = ref.watch(monthMovementsProvider).where((m) => !_hidden.contains(m.id)).toList();
    final summary = MonthSummary.of(monthMovements);
    final totalBalance = balances.values.fold(0, (sum, b) => sum + b);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Billetera y Gastos', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: mint,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.category, color: Colors.black87),
            tooltip: 'Categorías',
            onPressed: () => showCategoriesManager(context),
          ),
          IconButton(
            icon: const Icon(Icons.account_balance_wallet, color: Colors.black87),
            tooltip: 'Cuentas',
            onPressed: () => showAccountsManager(context),
          ),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (v) => switch (v) {
              'asistente' => _abrirAsistente(context),
              'cierre' => _abrirCierre(context, _mesParaCierre()),
              'presupuesto' => _abrirPresupuesto(context),
              'comentarios' => showDialog<void>(context: context, builder: (_) => const RoastSettingsDialog()),
              _ => null,
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'asistente', child: ListTile(leading: Icon(Icons.auto_awesome), title: Text('Armar presupuesto'))),
              PopupMenuItem(value: 'cierre', child: ListTile(leading: Icon(Icons.fact_check), title: Text('Cierre de mes'))),
              PopupMenuItem(value: 'presupuesto', child: ListTile(leading: Icon(Icons.pie_chart), title: Text('Presupuesto'))),
              PopupMenuItem(value: 'comentarios', child: ListTile(leading: Icon(Icons.emoji_emotions), title: Text('Comentarios graciosos'))),
            ],
          ),
        ],
      ),
      body: ListView(
        key: const Key('dashboard-list'),
        padding: const EdgeInsets.only(bottom: 80),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            color: mint.withValues(alpha: 0.3),
            child: Column(
              children: [
                const Text('Saldo Total Disponible', style: TextStyle(fontSize: 16)),
                Text(formatCop(totalBalance), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final acc in accounts)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Chip(
                            backgroundColor: Colors.white,
                            label: Text('${acc.name}: ${formatCop(balances[acc.id] ?? 0)}'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Mes anterior',
                onPressed: () => ref.read(selectedMonthProvider.notifier).previous(),
              ),
              Text('${meses[month.month - 1]} ${month.year}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Mes siguiente',
                onPressed: () => ref.read(selectedMonthProvider.notifier).next(),
              ),
            ],
          ),
          _ResumenMes(summary: summary),
          _TarjetaCierre(onOpen: (m) => _abrirCierre(context, m)),
          _TarjetaPresupuesto(
            onTap: () => _abrirPresupuesto(context),
            onWizard: () => _abrirAsistente(context),
          ),
          const SizedBox(height: 8),
          SizedBox(height: 130, child: _GraficoTipos(summary: summary)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Historial', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ),
          if (monthMovements.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Sin movimientos este mes', style: TextStyle(color: Colors.grey))),
            ),
          for (final m in monthMovements)
            Dismissible(
              key: ValueKey(m.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                color: Colors.red,
                child: const Icon(Icons.delete, color: Colors.white),
              ),
              onDismissed: (_) => _borrarConDeshacer(m),
              child: _MovementTile(movement: m, onTap: () => showMovementForm(context, existing: m)),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: mint,
        tooltip: 'Registrar movimiento',
        onPressed: () {
          if (accounts.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Primero crea una cuenta en el ícono de la billetera')),
            );
            return;
          }
          showMovementForm(context);
        },
        child: const Icon(Icons.add, color: Colors.black87),
      ),
    );
  }

  /// Mes que se cierra desde el menú: el que se está viendo si ya pasó,
  /// o el anterior si se está viendo el mes actual.
  DateTime _mesParaCierre() {
    final visto = ref.read(selectedMonthProvider);
    final now = DateTime.now();
    final actual = DateTime(now.year, now.month);
    return visto.isBefore(actual) ? visto : DateTime(actual.year, actual.month - 1);
  }

  void _abrirCierre(BuildContext context, DateTime month) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(month: month)));
  }

  void _abrirAsistente(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WizardScreen()));
  }

  void _abrirPresupuesto(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BudgetScreen()));
  }

  Future<void> _borrarConDeshacer(Movement m) async {
    setState(() => _hidden.add(m.id));
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(repositoryProvider);
    final borrado = await repo.deleteMovement(m.id);
    if (borrado == null) return;
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(borrado.title.isEmpty ? 'Movimiento eliminado' : '"${borrado.title}" eliminado'),
        action: SnackBarAction(
          label: 'DESHACER',
          onPressed: () async {
            await repo.restoreMovement(borrado);
            if (mounted) setState(() => _hidden.remove(borrado.id));
          },
        ),
      ),
    );
  }
}

class _ResumenMes extends StatelessWidget {
  const _ResumenMes({required this.summary});
  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    Widget dato(String label, int valor, Color color, String detalle) => Expanded(
          child: Column(
            children: [
              Text(label, style: const TextStyle(color: Colors.grey)),
              Text(formatCop(valor), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
              Text(detalle, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          dato('Entró', summary.ingresos, Colors.green.shade700,
              'Nómina ${formatCop(summary.nomina)} • Extra ${formatCop(summary.extra)}'),
          dato('Gastado', summary.gastado, Colors.red.shade700, 'Hormiga ${formatCop(summary.hormiga)}'),
        ],
      ),
    );
  }
}

/// Invita a ver el cierre del mes anterior, si tuvo gastos, hay topes y
/// todavía no se ha visto ni descartado.
class _TarjetaCierre extends ConsumerWidget {
  const _TarjetaCierre({required this.onOpen});
  final ValueChanged<DateTime> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final anterior = DateTime(now.year, now.month - 1);
    final settings = ref.watch(settingsProvider).value ?? const {};
    final hayTopes = (ref.watch(budgetsProvider).value ?? const []).isNotEmpty;
    if (!hayTopes || settings[reviewKey(anterior)] != null) return const SizedBox.shrink();
    final review = ref.watch(monthReviewProvider(anterior));
    if (review.summary.gastado == 0) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      color: Colors.amber.shade50,
      child: ListTile(
        leading: const Text('📊', style: TextStyle(fontSize: 26)),
        title: Text('¿Cómo te fue en ${meses[anterior.month - 1]}?'),
        subtitle: const Text('Mira tu cierre y ajusta los topes'),
        onTap: () => onOpen(anterior),
        trailing: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Descartar',
          onPressed: () => ref.read(repositoryProvider).setSetting(reviewKey(anterior), 'skip'),
        ),
      ),
    );
  }
}

/// Resumen del presupuesto del mes; invita a crear uno si no hay.
class _TarjetaPresupuesto extends ConsumerWidget {
  const _TarjetaPresupuesto({required this.onTap, required this.onWizard});
  final VoidCallback onTap;
  final VoidCallback onWizard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(budgetOverviewProvider);
    final hormiga = ref
        .watch(monthBudgetStatusProvider)
        .where((s) => s.budget.expenseType == ExpenseType.hormiga)
        .firstOrNull;
    final settings = ref.watch(settingsProvider).value ?? const {};

    // Bienvenida: invita al asistente si nunca lo hizo ni lo pospuso.
    if (!o.hasBudgets && hormiga == null && settings[ProfileKeys.wizardDone] == null) {
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        color: mint.withValues(alpha: 0.5),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('✨ Arma tu presupuesto en 2 minutos',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Te hacemos unas preguntas y armamos topes a tu medida.'),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => ref.read(repositoryProvider).setSetting(ProfileKeys.wizardDone, 'skip'),
                    child: const Text('Ahora no'),
                  ),
                  FilledButton(onPressed: onWizard, child: const Text('Empezar')),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (!o.hasBudgets && hormiga == null) {
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: ListTile(
          leading: const Icon(Icons.pie_chart_outline),
          title: const Text('Ponle topes a tu mes'),
          subtitle: const Text('Define cuánto quieres gastar por categoría y en antojos'),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
    }

    final ratio = o.limit == 0 ? 0.0 : o.spent / o.limit;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: InkWell(
        onTap: onTap,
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
                LinearProgressIndicator(
                  value: ratio.clamp(0, 1),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: budgetColor(ratio),
                ),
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
                  const Icon(Icons.warning_amber_rounded, size: 16, color: Colors.orange),
                  const SizedBox(width: 4),
                  const Expanded(child: Text('Antojos')),
                  Text('${formatCop(hormiga.spent)} / ${formatCop(hormiga.limit)}'),
                ]),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: hormiga.ratio.clamp(0, 1),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                  color: budgetColor(hormiga.ratio),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GraficoTipos extends StatelessWidget {
  const _GraficoTipos({required this.summary});
  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    if (summary.gastado == 0) return const Center(child: Text('Sin gastos este mes', style: TextStyle(color: Colors.grey)));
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
            PieChartSectionData(value: summary.hormiga.toDouble(), color: mint, title: 'Hormiga', radius: 44),
        ],
      ),
    );
  }
}

class _MovementTile extends ConsumerWidget {
  const _MovementTile({required this.movement, required this.onTap});
  final Movement movement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = movement;
    final accounts = ref.watch(allAccountsProvider).value ?? const {};
    final categories = ref.watch(allCategoriesProvider).value ?? const {};
    final cuenta = accounts[m.accountId]?.name ?? '?';
    final fecha = formatDate(m.date);

    switch (m.kind) {
      case MovementKind.expense:
        final cat = categories[m.categoryId];
        final esHormiga = m.expenseType == ExpenseType.hormiga;
        final color = cat == null ? Colors.blueGrey : Color(cat.color);
        return ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(cat == null ? Icons.local_offer : iconFor(cat.icon), color: color),
          ),
          title: Row(children: [
            Flexible(child: Text(m.title, overflow: TextOverflow.ellipsis)),
            if (esHormiga) const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(Icons.warning_amber_rounded, size: 16, color: Colors.orange),
            ),
          ]),
          subtitle: Text('${cat?.name ?? 'Sin categoría'} • $cuenta • $fecha'),
          trailing: Text('-${formatCop(m.amount)}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
        );
      case MovementKind.income:
        final origen = m.incomeKind == IncomeKind.nomina ? 'Nómina' : 'Extra';
        return ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: Colors.green.withValues(alpha: 0.15),
            child: Icon(m.incomeKind == IncomeKind.nomina ? Icons.work : Icons.bolt, color: Colors.green),
          ),
          title: Text(m.title.isEmpty ? origen : m.title),
          subtitle: Text('$origen • $cuenta • $fecha'),
          trailing: Text('+${formatCop(m.amount)}',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.green.shade700)),
        );
      case MovementKind.transfer:
        final destino = accounts[m.toAccountId]?.name ?? '?';
        return ListTile(
          onTap: onTap,
          leading: const CircleAvatar(child: Icon(Icons.swap_horiz)),
          title: Text(m.title.isEmpty ? 'Transferencia' : m.title),
          subtitle: Text('$cuenta → $destino • $fecha'),
          trailing: Text(formatCop(m.amount), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        );
    }
  }
}
