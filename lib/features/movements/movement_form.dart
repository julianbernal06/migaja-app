import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/dates.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/categories/categories_sheet.dart';
import 'package:gastos_hormiga/features/roast/roast_providers.dart';
import 'package:gastos_hormiga/shared/category_style.dart';
import 'package:gastos_hormiga/shared/dialogs.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// Abre el formulario para crear o editar un movimiento.
///
/// [context] debe ser uno que siga vivo (el del dashboard), no el de otra
/// hoja que se va a cerrar.
Future<void> showMovementForm(
  BuildContext context, {
  Movement? existing,
  MovementKind initialKind = MovementKind.expense,
  int? initialAccountId,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => MovementForm(existing: existing, initialKind: initialKind, initialAccountId: initialAccountId),
  );
}

class MovementForm extends ConsumerStatefulWidget {
  const MovementForm({super.key, this.existing, this.initialKind = MovementKind.expense, this.initialAccountId});

  final Movement? existing;
  final MovementKind initialKind;
  final int? initialAccountId;

  @override
  ConsumerState<MovementForm> createState() => _MovementFormState();
}

class _MovementFormState extends ConsumerState<MovementForm> {
  late MovementKind _kind;
  late final TextEditingController _amount;
  late final TextEditingController _title;
  late DateTime _date;
  int? _accountId;
  int? _toAccountId;
  int? _categoryId;
  /// ¿Es un antojo? (Si la categoría es fija, se ignora: el gasto es fijo.)
  bool _hormiga = false;

  /// Si la persona ya eligió a mano, las sugerencias no le cambian la elección.
  bool _categoryTouched = false;
  bool _typeTouched = false;
  IncomeKind _incomeKind = IncomeKind.extra;
  String? _error;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _kind = e?.kind ?? widget.initialKind;
    _amount = TextEditingController(text: e == null ? '' : formatCopDigits(e.amount));
    _title = TextEditingController(text: e?.title ?? '');
    _date = e?.date ?? ref.read(clockProvider)();
    _accountId = e?.accountId ?? widget.initialAccountId;
    _toAccountId = e?.toAccountId;
    _categoryId = e?.categoryId;
    _hormiga = e?.expenseType == ExpenseType.hormiga;
    _incomeKind = e?.incomeKind ?? IncomeKind.extra;
    if (e == null) unawaited(_suggestFromLastExpense());
  }

  /// Gasto nuevo: sugiere la última categoría usada y si fue antojo.
  Future<void> _suggestFromLastExpense() async {
    final last = await ref.read(reposProvider).movements.lastExpense();
    if (!mounted || last == null) return;
    final activa = (ref.read(categoriesProvider).value ?? const []).any((c) => c.id == last.categoryId);
    setState(() {
      if (!_categoryTouched && activa) _categoryId = last.categoryId;
      if (!_typeTouched && !_categoryTouched && activa) _hormiga = last.expenseType == ExpenseType.hormiga;
    });
  }

  /// Al elegir categoría: marca "antojo" si el último gasto de esa categoría
  /// lo fue (ej. "Comida fuera" con tintos). Sin historial: sin marcar.
  Future<void> _suggestTypeFor(int? categoryId) async {
    if (categoryId == null || _typeTouched || _editing) return;
    final last = await ref.read(reposProvider).movements.lastExpense(categoryId: categoryId);
    if (!mounted || _typeTouched || categoryId != _categoryId) return;
    setState(() => _hormiga = last?.expenseType == ExpenseType.hormiga);
  }

  /// El tipo del gasto sale de la categoría y de la casilla de antojo.
  ExpenseType _expenseTypeFor(ExpenseCategory? category) {
    if (category?.fixed ?? false) return ExpenseType.fijo;
    return _hormiga ? ExpenseType.hormiga : ExpenseType.variable;
  }

  bool _categoryIsFixed(List<ExpenseCategory> categories) =>
      categories.where((c) => c.id == _categoryId).firstOrNull?.fixed ?? false;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: ref.read(clockProvider)().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    // Conserva la hora para que el orden del historial siga teniendo sentido.
    setState(() => _date = DateTime(picked.year, picked.month, picked.day, _date.hour, _date.minute, _date.second));
  }

  Future<void> _save() async {
    final amount = parseCop(_amount.text) ?? 0;
    final String? error = switch (_kind) {
      _ when amount <= 0 => 'Escribe un monto mayor a \$0',
      _ when _accountId == null => 'Elige una cuenta',
      MovementKind.expense when _title.text.trim().isEmpty => 'Escribe una descripción',
      MovementKind.expense when _categoryId == null => 'Elige una categoría',
      MovementKind.transfer when _toAccountId == null || _toAccountId == _accountId => 'Elige una cuenta destino distinta',
      _ => null,
    };
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    final repo = ref.read(reposProvider);
    final roasts = ref.read(roastServiceProvider);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final id = await guard(
      messenger,
      () => repo.movements.save(
        id: widget.existing?.id,
        kind: _kind,
        amount: amount,
        date: _date,
        title: _title.text,
        accountId: _accountId!,
        toAccountId: _toAccountId,
        categoryId: _categoryId,
        expenseType: _expenseTypeFor(ref.read(allCategoriesProvider).value?[_categoryId]),
        incomeKind: _incomeKind,
      ),
    );
    if (id == null) return; // falló: el formulario queda abierto con lo escrito

    // Comentario gracioso solo para gastos nuevos (no al editar). Si el
    // comentario falla, el gasto ya quedó guardado: no se molesta al usuario.
    String? roast;
    if (!_editing && _kind == MovementKind.expense) {
      try {
        roast = await roasts.afterSave(id);
      } catch (e, stack) {
        developer.log('No se pudo generar el comentario', name: 'gastos_hormiga', error: e, stackTrace: stack);
      }
    }
    navigator.pop();
    if (roast != null) showRoast(messenger, roast);
  }

  /// Opciones activas + la que ya tenía el movimiento aunque esté archivada,
  /// para que al editar no desaparezca del selector.
  List<T> _withCurrent<T>(List<T> active, Map<int, T> all, int? currentId, int Function(T) idOf) {
    if (currentId == null || active.any((x) => idOf(x) == currentId)) return active;
    final current = all[currentId];
    return current == null ? active : [...active, current];
  }

  @override
  Widget build(BuildContext context) {
    final accounts = _withCurrent<Account>(
      ref.watch(accountsProvider).value ?? const [],
      ref.watch(allAccountsProvider).value ?? const {},
      _accountId,
      (a) => a.id,
    );
    final categories = _withCurrent<ExpenseCategory>(
      ref.watch(categoriesProvider).value ?? const [],
      ref.watch(allCategoriesProvider).value ?? const {},
      _categoryId,
      (c) => c.id,
    );

    // Valores por defecto cuando cargan las listas.
    if (_accountId == null && accounts.isNotEmpty) _accountId = accounts.first.id;
    if (_categoryId == null && categories.isNotEmpty) _categoryId = categories.first.id;
    if (!accounts.any((a) => a.id == _accountId)) _accountId = accounts.isEmpty ? null : accounts.first.id;
    if (!categories.any((c) => c.id == _categoryId)) _categoryId = categories.isEmpty ? null : categories.first.id;
    final destinos = accounts.where((a) => a.id != _accountId).toList();
    if (!destinos.any((a) => a.id == _toAccountId)) _toAccountId = destinos.isEmpty ? null : destinos.first.id;

    final titulo = switch (_kind) {
      MovementKind.expense => _editing ? 'Editar gasto' : 'Registrar gasto',
      MovementKind.income => _editing ? 'Editar ingreso' : 'Agregar dinero',
      MovementKind.transfer => _editing ? 'Editar transferencia' : 'Transferir entre cuentas',
    };

    final p = context.palette;
    final label = context.text.labelLarge?.copyWith(color: p.muted);

    return SheetBody(
      title: titulo,
      children: [
        SegmentedButton<MovementKind>(
          segments: [
            const ButtonSegment(value: MovementKind.expense, label: Text('Gasto'), icon: Icon(Icons.north_east_rounded)),
            const ButtonSegment(value: MovementKind.income, label: Text('Ingreso'), icon: Icon(Icons.south_west_rounded)),
            ButtonSegment(
              value: MovementKind.transfer,
              label: const Text('Mover'),
              icon: const Icon(Icons.swap_horiz_rounded),
              enabled: accounts.length >= 2,
            ),
          ],
          selected: {_kind},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() {
            _kind = s.first;
            _error = null;
          }),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _amount,
          autofocus: !_editing,
          keyboardType: TextInputType.number,
          inputFormatters: [CopInputFormatter()],
          style: context.text.headlineSmall?.copyWith(fontFeatures: tabularFigures),
          decoration: const InputDecoration(labelText: 'Monto', prefixText: '\$ '),
        ),
        fieldGap,
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: _kind == MovementKind.expense ? 'Descripción' : 'Nota (opcional)',
          ),
        ),
        fieldGap,
        _DateField(date: _date, onTap: _pickDate),
        fieldGap,
        DropdownButtonFormField<int>(
          isExpanded: true,
          key: ValueKey('cuenta-$_kind-$_accountId'),
          initialValue: _accountId,
          borderRadius: BorderRadius.circular(AppRadius.md),
          decoration: InputDecoration(
            labelText: switch (_kind) {
              MovementKind.expense => 'Descontar de',
              MovementKind.income => 'Entra a',
              MovementKind.transfer => 'Sale de',
            },
          ),
          items: [for (final a in accounts) DropdownMenuItem(value: a.id, child: Text(a.name, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => _accountId = v),
        ),
        if (_kind == MovementKind.transfer) ...[
          fieldGap,
          DropdownButtonFormField<int>(
            isExpanded: true,
            key: ValueKey('destino-$_accountId-$_toAccountId'),
            initialValue: _toAccountId,
            borderRadius: BorderRadius.circular(AppRadius.md),
            decoration: const InputDecoration(labelText: 'Llega a'),
            items: [for (final a in destinos) DropdownMenuItem(value: a.id, child: Text(a.name, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _toAccountId = v),
          ),
        ],
        if (_kind == MovementKind.expense) ...[
          fieldGap,
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  key: ValueKey('categoria-$_categoryId-${categories.length}'),
                  initialValue: _categoryId,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: [
                    for (final c in categories)
                      DropdownMenuItem(
                        value: c.id,
                        child: Row(children: [
                          Icon(iconFor(c.icon), color: Color(c.color), size: 20),
                          const SizedBox(width: 10),
                          Flexible(child: Text(c.name, overflow: TextOverflow.ellipsis)),
                        ]),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _categoryId = v;
                      _categoryTouched = true;
                    });
                    unawaited(_suggestTypeFor(v));
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Nueva categoría',
                icon: const Icon(Icons.add_rounded),
                onPressed: () async {
                  final id = await showCategoryEditor(context);
                  if (id == null || !mounted) return;
                  setState(() {
                    _categoryId = id;
                    _categoryTouched = true;
                  });
                  unawaited(_suggestTypeFor(id));
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Fijo o variable lo decide la categoría; aquí solo se marca si es antojo.
          if (_categoryIsFixed(categories))
            InfoBanner(
              color: p.chartFijo,
              icon: Icons.lock_outline_rounded,
              child: const Text('Gasto fijo: se paga cada mes.'),
            )
          else
            Material(
              color: _hormiga ? p.hormiga.withValues(alpha: 0.12) : context.colors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
              clipBehavior: Clip.antiAlias,
              child: CheckboxListTile(
                value: _hormiga,
                onChanged: (v) => setState(() {
                  _hormiga = v ?? false;
                  _typeTouched = true;
                }),
                title: const Text('☕ Es un antojo (gasto hormiga)'),
                subtitle: const Text('Tintos, snacks, mecato... cuenta para tu tope de antojos.'),
                controlAffinity: ListTileControlAffinity.trailing,
              ),
            ),
        ],
        if (_kind == MovementKind.income) ...[
          const SizedBox(height: 16),
          Text('Origen', style: label),
          const SizedBox(height: 8),
          SegmentedButton<IncomeKind>(
            segments: const [
              ButtonSegment(value: IncomeKind.nomina, label: Text('Nómina'), icon: Icon(Icons.work_outline_rounded)),
              ButtonSegment(value: IncomeKind.extra, label: Text('Extra'), icon: Icon(Icons.bolt_rounded)),
            ],
            selected: {_incomeKind},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _incomeKind = s.first),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          InfoBanner(
            color: context.colors.error,
            icon: Icons.error_outline_rounded,
            child: Text(_error!, style: TextStyle(color: context.colors.error)),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          style: primaryButtonStyle,
          onPressed: _save,
          child: Text(_editing ? 'Guardar cambios' : 'Guardar'),
        ),
      ],
    );
  }
}

/// Fecha del movimiento, con el mismo aspecto que los demás campos.
class _DateField extends StatelessWidget {
  const _DateField({required this.date, required this.onTap});
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.surfaceContainer,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.calendar_today_outlined, size: 20, color: context.palette.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Fecha', style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                    Text(formatDate(date), style: context.text.bodyLarge),
                  ],
                ),
              ),
              Icon(Icons.edit_outlined, size: 18, color: context.palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}
