import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/features/accounts/accounts_sheet.dart';
import 'package:gastos_hormiga/features/appearance/appearance.dart';
import 'package:gastos_hormiga/features/budget/budget_screen.dart';
import 'package:gastos_hormiga/features/categories/categories_sheet.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/budget_card.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/category_chart.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/month_summary_row.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/movement_tile.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/review_card.dart';
import 'package:gastos_hormiga/features/movements/movement_form.dart';
import 'package:gastos_hormiga/features/review/review_screen.dart';
import 'package:gastos_hormiga/features/roast/roast_settings_dialog.dart';
import 'package:gastos_hormiga/features/wizard/wizard_screen.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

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
    final month = ref.watch(selectedMonthProvider);
    final loading = <AsyncValue<Object>>[
      ref.watch(accountsProvider),
      ref.watch(categoriesProvider),
      ref.watch(budgetsProvider),
      ref.watch(allAccountsProvider),
      ref.watch(allCategoriesProvider),
      ref.watch(settingsProvider),
      ref.watch(movementsInMonthProvider(month)),
    ];
    final error = loading.map((a) => a.error).nonNulls.firstOrNull;
    if (error != null) {
      return Scaffold(body: Center(child: Text('Error cargando datos: $error')));
    }
    if (loading.any((a) => !a.hasValue)) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final accounts = ref.watch(accountsProvider).requireValue;
    final balances = ref.watch(balancesProvider);
    final monthMovements = ref.watch(monthMovementsProvider).where((m) => !_hidden.contains(m.id)).toList();
    final summary = MonthSummary.of(monthMovements);
    // Disponible = cuentas de uso diario. Lo apartado (matrícula, ahorro...)
    // se muestra aparte: no es plata para gastar.
    var disponible = 0, apartado = 0;
    for (final a in accounts) {
      if (a.reserved) {
        apartado += balances[a.id] ?? 0;
      } else {
        disponible += balances[a.id] ?? 0;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Migaja'),
        actions: [
          IconButton(
            icon: const Icon(Icons.category_outlined),
            tooltip: 'Categorías',
            onPressed: () => showCategoriesManager(context),
          ),
          IconButton(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            tooltip: 'Cuentas',
            onPressed: () => showAccountsManager(context),
          ),
          _MenuButton(
            onWizard: () => _push(const WizardScreen()),
            onReview: () => _push(ReviewScreen(month: _mesParaCierre())),
            onBudget: () => _push(const BudgetScreen()),
            onRoastSettings: () => showDialog<void>(context: context, builder: (_) => const RoastSettingsDialog()),
            onAppearance: () => showDialog<void>(context: context, builder: (_) => const AppearanceDialog()),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        key: const Key('dashboard-list'),
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: _BalanceCard(total: disponible, reserved: apartado, accounts: accounts, balances: balances),
          ),
          _MonthSelector(month: month),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                MonthSummaryRow(summary: summary),
                ReviewCard(onOpen: (m) => _push(ReviewScreen(month: m))),
                BudgetCard(
                  onOpenBudget: () => _push(const BudgetScreen()),
                  onOpenWizard: () => _push(const WizardScreen()),
                ),
                const SizedBox(height: 12),
                CategoryChart(movements: monthMovements),
              ],
            ),
          ),
          const SectionHeader('Historial'),
          if (monthMovements.isEmpty)
            const EmptyState(icon: Icons.receipt_long_outlined, message: 'Sin movimientos este mes'),
          for (final m in monthMovements)
            Dismissible(
              key: ValueKey(m.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                color: context.palette.danger.withValues(alpha: 0.15),
                child: Icon(Icons.delete_outline, color: context.palette.danger),
              ),
              onDismissed: (_) => _borrarConDeshacer(m),
              child: MovementTile(movement: m, onTap: () => showMovementForm(context, existing: m)),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Registrar movimiento',
        icon: const Icon(Icons.add_rounded),
        label: const Text('Registrar'),
        onPressed: () {
          if (accounts.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Primero crea una cuenta en el ícono de la billetera')),
            );
            return;
          }
          showMovementForm(context);
        },
      ),
    );
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  /// Mes que se cierra desde el menú: el que se está viendo si ya pasó,
  /// o el anterior si se está viendo el mes actual.
  DateTime _mesParaCierre() {
    final visto = ref.read(selectedMonthProvider);
    final actual = monthOf(ref.read(clockProvider)());
    return visto.isBefore(actual) ? visto : DateTime(actual.year, actual.month - 1);
  }

  Future<void> _borrarConDeshacer(Movement m) async {
    setState(() => _hidden.add(m.id));
    final messenger = ScaffoldMessenger.of(context);
    final movements = ref.read(reposProvider).movements;
    final borrado = await guard(messenger, () => movements.delete(m.id));
    if (borrado == null) {
      // Falló o ya no existía: que vuelva a aparecer si sigue en la base.
      if (mounted) setState(() => _hidden.remove(m.id));
      return;
    }
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(borrado.title.isEmpty ? 'Movimiento eliminado' : '"${borrado.title}" eliminado'),
        action: SnackBarAction(
          label: 'DESHACER',
          onPressed: () async {
            await guard(messenger, () => movements.restore(borrado));
            if (mounted) setState(() => _hidden.remove(borrado.id));
          },
        ),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.onWizard,
    required this.onReview,
    required this.onBudget,
    required this.onRoastSettings,
    required this.onAppearance,
  });
  final VoidCallback onWizard, onReview, onBudget, onRoastSettings, onAppearance;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Más opciones',
      icon: const Icon(Icons.more_horiz_rounded),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        _item(onWizard, Icons.auto_awesome_outlined, 'Armar presupuesto'),
        _item(onReview, Icons.fact_check_outlined, 'Cierre de mes'),
        _item(onBudget, Icons.donut_large_outlined, 'Presupuesto'),
        const PopupMenuDivider(),
        _item(onRoastSettings, Icons.emoji_emotions_outlined, 'Comentarios graciosos'),
        _item(onAppearance, Icons.contrast_rounded, 'Apariencia'),
      ],
    );
  }

  PopupMenuItem<VoidCallback> _item(VoidCallback action, IconData icon, String label) => PopupMenuItem(
        value: action,
        child: Row(children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ]),
      );
}

/// Tarjeta principal: saldo disponible, lo apartado y el saldo por cuenta.
class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.total, required this.reserved, required this.accounts, required this.balances});
  final int total;
  final int reserved;
  final List<Account> accounts;
  final Map<int, int> balances;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: LinearGradient(
          colors: [p.heroStart, p.heroEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Saldo Total Disponible', style: context.text.labelLarge?.copyWith(color: p.onHero.withValues(alpha: 0.8))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatCop(total),
              style: context.text.displaySmall?.copyWith(color: p.onHero, fontFeatures: tabularFigures),
            ),
          ),
          if (accounts.any((a) => a.reserved))
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(children: [
                Icon(Icons.savings_outlined, size: 16, color: p.onHero.withValues(alpha: 0.8)),
                const SizedBox(width: 6),
                Text(
                  'Apartado: ${formatCop(reserved)}',
                  style: context.text.labelLarge?.copyWith(color: p.onHero.withValues(alpha: 0.8), fontFeatures: tabularFigures),
                ),
              ]),
            ),
          if (accounts.isNotEmpty) ...[
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final acc in accounts)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: p.onHero.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (acc.reserved) ...[
                          Icon(Icons.savings_outlined, size: 14, color: p.onHero),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          '${acc.name} · ${formatCop(balances[acc.id] ?? 0)}',
                          style: context.text.labelMedium?.copyWith(color: p.onHero, fontFeatures: tabularFigures),
                        ),
                      ]),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MonthSelector extends ConsumerWidget {
  const _MonthSelector({required this.month});
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(selectedMonthProvider.notifier);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(icon: const Icon(Icons.chevron_left_rounded), tooltip: 'Mes anterior', onPressed: notifier.previous),
          Container(
            constraints: const BoxConstraints(minWidth: 150),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: context.colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Text('${monthName(month)} ${month.year}', textAlign: TextAlign.center, style: context.text.titleSmall),
          ),
          IconButton(icon: const Icon(Icons.chevron_right_rounded), tooltip: 'Mes siguiente', onPressed: notifier.next),
        ],
      ),
    );
  }
}
