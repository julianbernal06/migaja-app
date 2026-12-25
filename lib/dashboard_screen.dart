import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';

import 'expense.dart';
import 'expense_provider.dart';
import 'money.dart';

const _mint = Color(0xFF98FF98);

const _meses = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsProvider);
    final expensesAsync = ref.watch(expensesProvider);
    final incomesAsync = ref.watch(incomesProvider);

    if (accountsAsync.isLoading || expensesAsync.isLoading || incomesAsync.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final error = accountsAsync.error ?? expensesAsync.error ?? incomesAsync.error;
    if (error != null) {
      return Scaffold(body: Center(child: Text('Error cargando datos: $error')));
    }

    final accounts = accountsAsync.value ?? const <Account>[];
    final balances = ref.watch(balancesProvider);
    final month = ref.watch(selectedMonthProvider);
    final monthExpenses = ref.watch(monthExpensesProvider);

    final totalBalance = balances.values.fold(0, (sum, b) => sum + b);

    var totalFijo = 0, totalVariable = 0, totalHormiga = 0;
    for (final exp in monthExpenses) {
      switch (exp.type) {
        case ExpenseType.fijo:
          totalFijo += exp.amount;
        case ExpenseType.variable:
          totalVariable += exp.amount;
        case ExpenseType.hormiga:
          totalHormiga += exp.amount;
      }
    }
    final totalMes = totalFijo + totalVariable + totalHormiga;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Billetera y Gastos', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: _mint,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.account_balance_wallet, color: Colors.black87),
            tooltip: 'Gestionar Cuentas',
            onPressed: () => _mostrarGestorCuentas(context, ref),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            color: _mint.withValues(alpha: 0.3),
            child: Column(
              children: [
                const Text('Saldo Total Disponible', style: TextStyle(fontSize: 16)),
                Text(formatCop(totalBalance), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: accounts
                        .map((acc) => Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Chip(
                                backgroundColor: Colors.white,
                                label: Text('${acc.name}: ${formatCop(balances[acc.id] ?? 0)}'),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          // Selector de mes
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Mes anterior',
                onPressed: () => ref.read(selectedMonthProvider.notifier).previous(),
              ),
              Text('${_meses[month.month - 1]} ${month.year}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Mes siguiente',
                onPressed: () => ref.read(selectedMonthProvider.notifier).next(),
              ),
            ],
          ),
          Text('Gastado en el mes: ${formatCop(totalMes)}  •  Hormiga: ${formatCop(totalHormiga)}'),
          const SizedBox(height: 10),
          SizedBox(
            height: 140,
            child: totalMes == 0
                ? const Center(child: Text('Sin gastos este mes'))
                : PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 30,
                      sections: [
                        if (totalFijo > 0)
                          PieChartSectionData(value: totalFijo.toDouble(), color: Colors.blueGrey, title: 'Fijo', radius: 35),
                        if (totalVariable > 0)
                          PieChartSectionData(value: totalVariable.toDouble(), color: Colors.grey, title: 'Var', radius: 35),
                        if (totalHormiga > 0)
                          PieChartSectionData(value: totalHormiga.toDouble(), color: _mint, title: 'Hormiga', radius: 45),
                      ],
                    ),
                  ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Historial', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: monthExpenses.length,
              itemBuilder: (context, index) {
                final exp = monthExpenses[index];
                final esHormiga = exp.type == ExpenseType.hormiga;
                return Dismissible(
                  key: ValueKey(exp.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    color: Colors.red,
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) => _borrarGastoConDeshacer(context, ref, exp.id),
                  child: ListTile(
                    leading: Icon(
                      esHormiga ? Icons.warning_amber_rounded : Icons.local_offer,
                      color: esHormiga ? Colors.orange : Colors.blueGrey,
                    ),
                    title: Text(exp.title),
                    subtitle: Text('${exp.category} • ${exp.date.day}/${exp.date.month}/${exp.date.year}'),
                    trailing: Text(
                      '-${formatCop(exp.amount)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: _mint,
        onPressed: () {
          if (accounts.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Primero crea una cuenta en el ícono de la billetera')),
            );
            return;
          }
          _mostrarRegistroRapido(context, ref, accounts);
        },
        child: const Icon(Icons.add, color: Colors.black87),
      ),
    );
  }

  Future<void> _borrarGastoConDeshacer(BuildContext context, WidgetRef ref, int expenseId) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(repositoryProvider);
    final borrado = await repo.deleteExpense(expenseId);
    if (borrado == null) return;
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Gasto "${borrado.title}" eliminado'),
        action: SnackBarAction(label: 'DESHACER', onPressed: () => repo.restoreExpense(borrado)),
      ),
    );
  }

  /// [ref] es el del dashboard: sigue vivo aunque esta hoja se cierre.
  /// El `sheetRef` del Consumer solo sirve para observar datos mientras la
  /// hoja está abierta; usarlo después de cerrarla lanza error en Riverpod 3.
  void _mostrarGestorCuentas(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      // Consumer para que la lista se actualice mientras la hoja está abierta
      builder: (sheetContext) => Consumer(
        builder: (sheetContext, sheetRef, _) {
          final accounts = sheetRef.watch(accountsProvider).value ?? const <Account>[];
          final balances = sheetRef.watch(balancesProvider);
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Mis Cuentas', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                if (accounts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text('No hay cuentas creadas aún.', style: TextStyle(color: Colors.grey)),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: accounts.length,
                    itemBuilder: (_, index) {
                      final cuenta = accounts[index];
                      final saldo = balances[cuenta.id] ?? 0;
                      return Card(
                        elevation: 1,
                        child: ListTile(
                          leading: const Icon(Icons.account_balance, color: Colors.blueGrey),
                          title: Text(cuenta.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Saldo: ${formatCop(saldo)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.add_circle, color: Colors.green),
                                tooltip: 'Agregar dinero',
                                onPressed: () {
                                  Navigator.pop(sheetContext);
                                  _mostrarAgregarFondos(context, ref, cuenta);
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.redAccent),
                                tooltip: 'Quitar cuenta',
                                onPressed: () => _confirmarQuitarCuenta(sheetContext, ref, cuenta, saldo),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                const Divider(height: 30),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: _mint, minimumSize: const Size(double.infinity, 50)),
                  icon: const Icon(Icons.add, color: Colors.black87),
                  label: const Text('Crear Nueva Cuenta', style: TextStyle(color: Colors.black87)),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _mostrarNuevaCuenta(context, ref);
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmarQuitarCuenta(BuildContext context, WidgetRef ref, Account cuenta, int saldo) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('¿Quitar "${cuenta.name}"?'),
        content: Text(
          'Los gastos que ya registraste con esta cuenta se conservan en el historial.'
          '${saldo != 0 ? '\n\nOjo: todavía tiene ${formatCop(saldo)}, que dejará de sumar a tu saldo total.' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Quitar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmado == true) {
      await ref.read(repositoryProvider).removeAccount(cuenta.id);
    }
  }

  Widget _campoMonto(String label, ValueChanged<int> onChanged, {bool autofocus = false}) {
    return TextField(
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      inputFormatters: [CopInputFormatter()],
      decoration: InputDecoration(labelText: label, prefixText: '\$ '),
      onChanged: (val) => onChanged(parseCop(val) ?? 0),
    );
  }

  void _mostrarNuevaCuenta(BuildContext context, WidgetRef ref) {
    var nombre = '';
    var saldo = 0;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Nueva Cuenta', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            TextField(
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nombre (Ej. Nequi)'),
              onChanged: (val) => nombre = val.trim(),
            ),
            _campoMonto('Saldo inicial', (v) => saldo = v),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _mint, minimumSize: const Size(double.infinity, 50)),
              onPressed: () {
                if (nombre.isNotEmpty) {
                  ref.read(repositoryProvider).addAccount(nombre, saldo);
                  Navigator.pop(sheetContext);
                }
              },
              child: const Text('Crear Cuenta', style: TextStyle(color: Colors.black87)),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _mostrarAgregarFondos(BuildContext context, WidgetRef ref, Account cuenta) {
    var monto = 0;
    var nota = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Agregar dinero a ${cuenta.name}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            _campoMonto('Monto a ingresar', (v) => monto = v, autofocus: true),
            TextField(
              decoration: const InputDecoration(labelText: 'Nota (opcional, ej. Mesada)'),
              onChanged: (val) => nota = val.trim(),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _mint, minimumSize: const Size(double.infinity, 50)),
              onPressed: () {
                if (monto > 0) {
                  ref.read(repositoryProvider).addIncome(cuenta.id, monto, note: nota);
                  Navigator.pop(sheetContext);
                }
              },
              child: const Text('Sumar Saldo', style: TextStyle(color: Colors.black87)),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _mostrarRegistroRapido(BuildContext context, WidgetRef ref, List<Account> accounts) {
    var titulo = '';
    var monto = 0;
    var tipo = ExpenseType.hormiga;
    var categoria = 'Alimentación';
    var cuentaId = accounts.first.id;
    const categorias = ['Arriendo', 'Servicios Públicos', 'Internet', 'Ocio', 'Universidad', 'Alimentación', 'Transporte', 'Otro'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom, left: 16, right: 16, top: 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Registrar Gasto', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                TextField(
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                  onChanged: (val) => titulo = val.trim(),
                ),
                _campoMonto('Valor a descontar', (v) => monto = v),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: cuentaId,
                  decoration: const InputDecoration(labelText: 'Descontar de:'),
                  items: accounts.map((acc) => DropdownMenuItem(value: acc.id, child: Text(acc.name))).toList(),
                  onChanged: (val) => setState(() => cuentaId = val!),
                ),
                DropdownButtonFormField<String>(
                  initialValue: categoria,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: categorias.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
                  onChanged: (val) => setState(() => categoria = val!),
                ),
                DropdownButtonFormField<ExpenseType>(
                  initialValue: tipo,
                  decoration: const InputDecoration(labelText: 'Tipo de Gasto'),
                  items: const [
                    DropdownMenuItem(value: ExpenseType.fijo, child: Text('Gasto Fijo')),
                    DropdownMenuItem(value: ExpenseType.variable, child: Text('Gasto Variable')),
                    DropdownMenuItem(value: ExpenseType.hormiga, child: Text('Gasto Hormiga')),
                  ],
                  onChanged: (val) => setState(() => tipo = val!),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _mint, minimumSize: const Size(double.infinity, 50)),
                  onPressed: () {
                    if (titulo.isNotEmpty && monto > 0) {
                      ref.read(repositoryProvider).addExpense(titulo, monto, categoria, cuentaId, tipo);
                      Navigator.pop(sheetContext);
                    }
                  },
                  child: const Text('Guardar y Descontar', style: TextStyle(color: Colors.black87)),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
