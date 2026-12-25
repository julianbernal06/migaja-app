import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/domain/finance.dart';
import 'package:gastos_hormiga/features/accounts/accounts_sheet.dart';
import 'package:gastos_hormiga/features/budget/budget_screen.dart';
import 'package:gastos_hormiga/features/categories/categories_sheet.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/budget_card.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/month_summary_row.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/movement_tile.dart';
import 'package:gastos_hormiga/features/dashboard/widgets/review_card.dart';
import 'package:gastos_hormiga/features/movements/movement_form.dart';
import 'package:gastos_hormiga/features/review/review_screen.dart';
import 'package:gastos_hormiga/features/roast/roast_settings_dialog.dart';
import 'package:gastos_hormiga/features/wizard/wizard_screen.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';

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
    final totalBalance = balances.values.fold(0, (sum, b) => sum + b);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Billetera y Gastos', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: AppColors.mint,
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
          _MenuButton(
            onWizard: () => _push(const WizardScreen()),
            onReview: () => _push(ReviewScreen(month: _mesParaCierre())),
            onBudget: () => _push(const BudgetScreen()),
            onRoastSettings: () => showDialog<void>(context: context, builder: (_) => const RoastSettingsDialog()),
          ),
        ],
      ),
      body: ListView(
        key: const Key('dashboard-list'),
        padding: const EdgeInsets.only(bottom: 80),
        children: [
          _BalanceHeader(total: totalBalance, accounts: accounts, balances: balances),
          _MonthSelector(month: month),
          MonthSummaryRow(summary: summary),
          ReviewCard(onOpen: (m) => _push(ReviewScreen(month: m))),
          BudgetCard(
            onOpenBudget: () => _push(const BudgetScreen()),
            onOpenWizard: () => _push(const WizardScreen()),
          ),
          const SizedBox(height: 8),
          SizedBox(height: 130, child: ExpenseTypeChart(summary: summary)),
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
              child: Center(child: Text('Sin movimientos este mes', style: TextStyle(color: AppColors.muted))),
            ),
          for (final m in monthMovements)
            Dismissible(
              key: ValueKey(m.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                color: AppColors.danger,
                child: const Icon(Icons.delete, color: Colors.white),
              ),
              onDismissed: (_) => _borrarConDeshacer(m),
              child: MovementTile(movement: m, onTap: () => showMovementForm(context, existing: m)),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.mint,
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
  const _MenuButton({required this.onWizard, required this.onReview, required this.onBudget, required this.onRoastSettings});
  final VoidCallback onWizard, onReview, onBudget, onRoastSettings;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Más opciones',
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        _item(onWizard, Icons.auto_awesome, 'Armar presupuesto'),
        _item(onReview, Icons.fact_check, 'Cierre de mes'),
        _item(onBudget, Icons.pie_chart, 'Presupuesto'),
        _item(onRoastSettings, Icons.emoji_emotions, 'Comentarios graciosos'),
      ],
    );
  }

  PopupMenuItem<VoidCallback> _item(VoidCallback action, IconData icon, String label) =>
      PopupMenuItem(value: action, child: ListTile(leading: Icon(icon), title: Text(label)));
}

class _BalanceHeader extends StatelessWidget {
  const _BalanceHeader({required this.total, required this.accounts, required this.balances});
  final int total;
  final List<Account> accounts;
  final Map<int, int> balances;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      color: AppColors.mint.withValues(alpha: 0.3),
      child: Column(
        children: [
          const Text('Saldo Total Disponible', style: TextStyle(fontSize: 16)),
          Text(formatCop(total), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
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
    );
  }
}

class _MonthSelector extends ConsumerWidget {
  const _MonthSelector({required this.month});
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(selectedMonthProvider.notifier);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(icon: const Icon(Icons.chevron_left), tooltip: 'Mes anterior', onPressed: notifier.previous),
        Text('${monthName(month)} ${month.year}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        IconButton(icon: const Icon(Icons.chevron_right), tooltip: 'Mes siguiente', onPressed: notifier.next),
      ],
    );
  }
}
