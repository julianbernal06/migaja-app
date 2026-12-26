import 'package:flutter/material.dart';

/// Sistema de diseño de la app: temas claro y oscuro.
///
/// - Los colores de Material (fondo, texto, botones) salen de un solo color
///   semilla, así ambos temas quedan armónicos y con buen contraste.
/// - Los colores con significado propio de la app (gasto, ingreso, alerta,
///   hormiga...) viven en [AppPalette], que tiene una versión por tema.
///   En los widgets se piden con `context.palette`, nunca con colores fijos.

/// Verde de marca (evolución del menta original).
const _seed = Color(0xFF1F9D6B);

/// Radios de esquina usados en toda la app.
abstract final class AppRadius {
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 22.0;
  static const xl = 28.0;
}

/// Colores con significado. Cada tema tiene su versión para mantener contraste.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.income,
    required this.expense,
    required this.warning,
    required this.hormiga,
    required this.success,
    required this.danger,
    required this.muted,
    required this.track,
    required this.heroStart,
    required this.heroEnd,
    required this.onHero,
    required this.chartFijo,
    required this.chartVariable,
    required this.chartHormiga,
  });

  final Color income;
  final Color expense;
  final Color warning;
  final Color hormiga;
  final Color success;
  final Color danger;

  /// Texto secundario.
  final Color muted;

  /// Fondo de las barras de progreso.
  final Color track;

  /// Degradado de la tarjeta de saldo.
  final Color heroStart;
  final Color heroEnd;
  final Color onHero;

  final Color chartFijo;
  final Color chartVariable;
  final Color chartHormiga;

  static const light = AppPalette(
    income: Color(0xFF16855A),
    expense: Color(0xFFD14343),
    warning: Color(0xFFDB8A00),
    hormiga: Color(0xFFE59400),
    success: Color(0xFF16855A),
    danger: Color(0xFFD14343),
    muted: Color(0xFF66706B),
    track: Color(0xFFE6EBE8),
    heroStart: Color(0xFF1F9D6B),
    heroEnd: Color(0xFF117552),
    onHero: Colors.white,
    chartFijo: Color(0xFF5B6B7A),
    chartVariable: Color(0xFFA7B1BB),
    chartHormiga: Color(0xFFF2A31B),
  );

  static const dark = AppPalette(
    income: Color(0xFF6BD8A1),
    expense: Color(0xFFFF8080),
    warning: Color(0xFFFFB84D),
    hormiga: Color(0xFFFFC24D),
    success: Color(0xFF6BD8A1),
    danger: Color(0xFFFF8080),
    muted: Color(0xFF9AA49F),
    track: Color(0xFF2A3430),
    heroStart: Color(0xFF1C6B4C),
    heroEnd: Color(0xFF123F2E),
    onHero: Color(0xFFEFFFF6),
    chartFijo: Color(0xFF94A8BA),
    chartVariable: Color(0xFF56636E),
    chartHormiga: Color(0xFFFFC24D),
  );

  /// Color de una barra de presupuesto según qué tan cerca está del tope.
  Color forRatio(double ratio) => ratio >= 1
      ? danger
      : ratio >= 0.8
          ? warning
          : success;

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      income: l(income, other.income),
      expense: l(expense, other.expense),
      warning: l(warning, other.warning),
      hormiga: l(hormiga, other.hormiga),
      success: l(success, other.success),
      danger: l(danger, other.danger),
      muted: l(muted, other.muted),
      track: l(track, other.track),
      heroStart: l(heroStart, other.heroStart),
      heroEnd: l(heroEnd, other.heroEnd),
      onHero: l(onHero, other.onHero),
      chartFijo: l(chartFijo, other.chartFijo),
      chartVariable: l(chartVariable, other.chartVariable),
      chartHormiga: l(chartHormiga, other.chartHormiga),
    );
  }
}

/// Atajos: `context.palette`, `context.colors`, `context.text`.
extension ThemeContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}

/// Números de ancho fijo: los montos quedan alineados en las listas.
const tabularFigures = [FontFeature.tabularFigures()];

/// Botón principal ancho (Guardar, Aplicar...). Se usa con `FilledButton`.
final primaryButtonStyle = FilledButton.styleFrom(minimumSize: const Size.fromHeight(52));

ThemeData buildAppTheme([Brightness brightness = Brightness.light]) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness).copyWith(
    // Fondos un poco más neutros que los que genera Material: se ve más limpio.
    surface: isDark ? const Color(0xFF0E1311) : const Color(0xFFF6F8F7),
    surfaceContainerLowest: isDark ? const Color(0xFF0A0E0C) : Colors.white,
    surfaceContainerLow: isDark ? const Color(0xFF151C19) : Colors.white,
    surfaceContainer: isDark ? const Color(0xFF1A221E) : const Color(0xFFF0F3F1),
    surfaceContainerHigh: isDark ? const Color(0xFF212A26) : const Color(0xFFE9EDEB),
    surfaceContainerHighest: isDark ? const Color(0xFF29332E) : const Color(0xFFE2E7E4),
  );
  final palette = isDark ? AppPalette.dark : AppPalette.light;
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);
  final text = base.textTheme.copyWith(
    displaySmall: base.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -1),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
    titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
    titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
  RoundedRectangleBorder rounded(double r) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));

  return base.copyWith(
    extensions: [palette],
    textTheme: text,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: isDark ? BorderSide.none : BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      iconColor: scheme.onSurfaceVariant,
      subtitleTextStyle: text.bodySmall?.copyWith(color: palette.muted),
      shape: rounded(AppRadius.md),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: scheme.error, width: 1.2),
      ),
      helperStyle: text.bodySmall?.copyWith(color: palette.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: rounded(AppRadius.md),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48), shape: rounded(AppRadius.md)),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: rounded(AppRadius.sm))),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: rounded(AppRadius.sm),
        side: BorderSide(color: scheme.outlineVariant),
        visualDensity: VisualDensity.comfortable,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: scheme.primaryContainer,
      labelStyle: text.labelLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outlineVariant,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: rounded(AppRadius.xl),
      titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: rounded(AppRadius.md),
      backgroundColor: isDark ? scheme.surfaceContainerHighest : scheme.inverseSurface,
      contentTextStyle: text.bodyMedium?.copyWith(color: isDark ? scheme.onSurface : scheme.onInverseSurface),
      actionTextColor: isDark ? scheme.primary : scheme.inversePrimary,
      closeIconColor: isDark ? scheme.onSurfaceVariant : scheme.onInverseSurface,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 2,
      shape: rounded(AppRadius.lg),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: rounded(AppRadius.md),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.5), space: 1, thickness: 1),
    checkboxTheme: CheckboxThemeData(shape: rounded(6)),
  );
}
