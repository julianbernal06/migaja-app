import 'package:flutter/material.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/shared/theme.dart';

/// Componentes visuales reutilizables. Toda pantalla debería armarse con
/// estos y con el tema, para que el diseño sea consistente.

/// Título de sección: "Historial", "Por categoría"...
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(20, 24, 20, 8)});
  final String text;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(child: Text(text, style: context.text.titleMedium)),
          ?trailing,
        ],
      ),
    );
  }
}

/// Ícono dentro de un cuadrado redondeado con fondo suave del mismo color.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, required this.color, this.size = 40});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: color, size: size * 0.52),
    );
  }
}

/// Barra de progreso redondeada que cambia de color según qué tan cerca
/// está del tope (verde → naranja al 80% → rojo al pasarse).
class BudgetBar extends StatelessWidget {
  const BudgetBar({super.key, required this.ratio, this.height = 8});
  final double ratio;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LinearProgressIndicator(
      value: ratio.clamp(0, 1),
      minHeight: height,
      borderRadius: BorderRadius.circular(height),
      color: p.forRatio(ratio),
      backgroundColor: p.track,
    );
  }
}

/// Monto en pesos con números de ancho fijo.
class AmountText extends StatelessWidget {
  const AmountText(this.amount, {super.key, this.prefix = '', this.style, this.color});
  final int amount;

  /// "+", "-" o "" (se antepone al "$").
  final String prefix;
  final TextStyle? style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final base = style ?? context.text.titleMedium;
    return Text(
      '$prefix${formatCop(amount)}',
      style: base?.copyWith(color: color, fontFeatures: tabularFigures),
    );
  }
}

/// Mensaje cuando una lista está vacía.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 40, color: muted.withValues(alpha: 0.6)),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: muted)),
        ],
      ),
    );
  }
}

/// Aviso destacado (alertas, consejos). [color] define el tono.
class InfoBanner extends StatelessWidget {
  const InfoBanner({super.key, required this.color, required this.child, this.icon, this.leading});
  final Color color;
  final IconData? icon;
  final Widget? leading;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) leading! else if (icon != null) Icon(icon, color: color, size: 22),
          if (leading != null || icon != null) const SizedBox(width: 12),
          Expanded(child: DefaultTextStyle.merge(style: context.text.bodyMedium, child: child)),
        ],
      ),
    );
  }
}

/// Dato con etiqueta arriba (ej. "Entró $1.200.000").
class StatBlock extends StatelessWidget {
  const StatBlock({super.key, required this.label, required this.amount, this.color, this.caption});
  final String label;
  final int amount;
  final Color? color;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.labelMedium?.copyWith(color: muted)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: AmountText(amount, color: color, style: context.text.titleLarge),
        ),
        if (caption != null) ...[
          const SizedBox(height: 2),
          Text(caption!, style: context.text.bodySmall?.copyWith(color: muted), maxLines: 2),
        ],
      ],
    );
  }
}

/// Contenido estándar de una hoja inferior: título, contenido y espacio para
/// el teclado.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.title, required this.children, this.scrollable = true});
  final String title;
  final List<Widget> children;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: context.text.headlineSmall),
        const SizedBox(height: 16),
        ...children,
      ],
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: scrollable ? SingleChildScrollView(child: content) : content,
        ),
      ),
    );
  }
}

/// Espacio vertical estándar entre campos de un formulario.
const fieldGap = SizedBox(height: 12);
