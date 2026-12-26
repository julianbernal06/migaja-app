import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/shared/category_style.dart';
import 'package:gastos_hormiga/shared/dialogs.dart';
import 'package:gastos_hormiga/shared/guard.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// Lista de categorías con opciones para crear, editar y quitar.
Future<void> showCategoriesManager(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _CategoriesSheet(),
  );
}

/// Diálogo para crear (sin [existing]) o editar una categoría.
/// Devuelve el id de la categoría guardada, o null si se canceló.
Future<int?> showCategoryEditor(BuildContext context, {ExpenseCategory? existing}) {
  return showDialog<int>(context: context, builder: (_) => _CategoryEditor(existing: existing));
}

class _CategoriesSheet extends ConsumerWidget {
  const _CategoriesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).value ?? const <ExpenseCategory>[];
    return SheetBody(
      title: 'Mis Categorías',
      children: [
        Card(
          child: Column(
            children: [
              for (final (i, c) in categories.indexed) ...[
                if (i > 0) const Divider(indent: 72),
                ListTile(
                  contentPadding: const EdgeInsets.only(left: 16, right: 4),
                  leading: IconBadge(iconFor(c.icon), color: Color(c.color)),
                  title: Text(c.name),
                  subtitle: Text(c.fixed ? 'Gasto fijo' : 'Variable'),
                  onTap: () => showCategoryEditor(context, existing: c),
                  trailing: IconButton(
                    icon: Icon(Icons.delete_outline_rounded, color: context.palette.danger),
                    tooltip: 'Quitar categoría',
                    onPressed: () => _quitar(context, ref, c),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: primaryButtonStyle,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Nueva Categoría'),
          onPressed: () => showCategoryEditor(context),
        ),
      ],
    );
  }

  Future<void> _quitar(BuildContext context, WidgetRef ref, ExpenseCategory c) async {
    final repo = ref.read(reposProvider);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirm(
      context,
      title: '¿Quitar "${c.name}"?',
      message: 'Ya no aparecerá al registrar gastos. Los gastos que ya tienen esta categoría la conservan.',
      action: 'Quitar',
    );
    if (!ok) return;
    if (!await guardOk(messenger, () => repo.categories.remove(c.id))) return;
    messenger.showSnackBar(SnackBar(content: Text('Categoría "${c.name}" quitada')));
  }
}

class _CategoryEditor extends ConsumerStatefulWidget {
  const _CategoryEditor({this.existing});
  final ExpenseCategory? existing;

  @override
  ConsumerState<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<_CategoryEditor> {
  late final TextEditingController _name = TextEditingController(text: widget.existing?.name ?? '');
  late String _icon = widget.existing?.icon ?? 'otro';
  late int _color = widget.existing?.color ?? categoryColors.first;
  late bool _fixed = widget.existing?.fixed ?? false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Escribe un nombre');
      return;
    }
    final existentes = ref.read(categoriesProvider).value ?? const <ExpenseCategory>[];
    final repetida = existentes.any((c) => c.id != widget.existing?.id && c.name.toLowerCase() == name.toLowerCase());
    if (repetida) {
      setState(() => _error = 'Ya tienes una categoría con ese nombre');
      return;
    }

    final repo = ref.read(reposProvider);
    final navigator = Navigator.of(context);
    final existing = widget.existing;
    final id = await guard(ScaffoldMessenger.of(context), () async {
      if (existing == null) return repo.categories.add(name, _icon, _color, fixed: _fixed);
      await repo.categories.update(existing.id, name: name, icon: _icon, color: _color, fixed: _fixed);
      return existing.id;
    });
    if (id != null) navigator.pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final color = Color(_color);
    final label = context.text.labelLarge?.copyWith(color: context.palette.muted);
    return AlertDialog(
      title: Row(
        children: [
          IconBadge(iconFor(_icon), color: color, size: 36),
          const SizedBox(width: 12),
          Expanded(child: Text(widget.existing == null ? 'Nueva categoría' : 'Editar categoría')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: widget.existing == null,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 40,
              decoration: InputDecoration(labelText: 'Nombre (ej. Gimnasio)', errorText: _error),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Gasto fijo'),
              subtitle: const Text('Se paga cada mes sí o sí (arriendo, cuotas, moto...).'),
              value: _fixed,
              onChanged: (v) => setState(() => _fixed = v),
            ),
            const SizedBox(height: 8),
            Text('Ícono', style: label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final entry in categoryIcons.entries)
                  _Choice(
                    selected: entry.key == _icon,
                    color: color,
                    onTap: () => setState(() => _icon = entry.key),
                    child: Icon(entry.value, color: entry.key == _icon ? Colors.white : color, size: 20),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Color', style: label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in categoryColors)
                  _Choice(
                    selected: c == _color,
                    color: Color(c),
                    filled: true,
                    onTap: () => setState(() => _color = c),
                    child: c == _color ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : const SizedBox(),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.color, required this.onTap, required this.child, this.filled = false});
  final bool selected;
  final bool filled;
  final Color color;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          color: filled || selected ? color : color.withValues(alpha: 0.14),
          border: selected ? Border.all(color: context.colors.onSurface, width: 2) : null,
        ),
        child: Center(child: child),
      ),
    );
  }
}
