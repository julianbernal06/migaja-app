import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/providers.dart';
import 'package:gastos_hormiga/core/money.dart';
import 'package:gastos_hormiga/features/wizard/budget_planner.dart';
import 'package:gastos_hormiga/features/wizard/budget_profile.dart';
import 'package:gastos_hormiga/features/wizard/plan_review_screen.dart';
import 'package:gastos_hormiga/features/wizard/wizard_providers.dart';
import 'package:gastos_hormiga/shared/theme.dart';
import 'package:gastos_hormiga/shared/widgets.dart';

/// Asistente "Arma tu presupuesto": preguntas cortas, una por pantalla.
class WizardScreen extends ConsumerStatefulWidget {
  const WizardScreen({super.key});

  @override
  ConsumerState<WizardScreen> createState() => _WizardScreenState();
}

class _WizardScreenState extends ConsumerState<WizardScreen> {
  final _page = PageController();
  late final BudgetProfile _p;
  late final bool _askAccount; // solo si la persona aún no tiene cuentas
  String _accountName = '';
  int? _accountBalance;
  int _index = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Si ya hizo el asistente antes, arranca con sus respuestas anteriores.
    final saved = ref.read(profilePrefsProvider).profile;
    // Copia: el asistente modifica el perfil y no debe tocar el del provider.
    _p = saved == null ? BudgetProfile() : BudgetProfile.decode(saved.encode());
    _askAccount = (ref.read(accountsProvider).value ?? const []).isEmpty;
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  List<_Step> get _steps => [
        _Step('Arma tu presupuesto', 'Unas preguntas rápidas (2 minutos)', _intro),
        _Step('Tus ingresos', 'Lo que te cae en la cuenta, ya con descuentos', _ingresos, validate: () {
          return _p.salary > 0 ? null : 'Escribe cuánto te llega al mes';
        }),
        _Step('Vivienda', '¿Cómo vives?', _vivienda),
        _Step('Estudio', '¿Estás estudiando?', _estudio),
        _Step('Transporte', '¿Cómo te mueves?', _transporte),
        _Step('Otros fijos', 'Pagos que llegan cada mes sí o sí', _otrosFijos),
        _Step('Tu colchón', '¿Tienes ahorro para emergencias?', _colchon),
        _Step('Fugas', '¿En qué se te va la plata sin darte cuenta?', _fugas),
        _Step('Tu prioridad', '¿Qué quieres lograr estos meses?', _prioridad),
        if (_askAccount) _Step('Tu cuenta principal', 'Donde te llega la nómina (opcional)', _cuenta),
      ];

  void _next() {
    final steps = _steps;
    final error = steps[_index].validate?.call();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    FocusScope.of(context).unfocus();
    if (_index == steps.length - 1) {
      _verPlan();
      return;
    }
    setState(() {
      _error = null;
      _index++;
    });
    _page.animateToPage(_index, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void _back() {
    if (_index == 0) {
      Navigator.pop(context);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _index--;
    });
    _page.animateToPage(_index, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void _verPlan() {
    final name = _accountName.trim();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlanReviewScreen(
        plan: planBudget(_p),
        profile: _p,
        mainAccount: _askAccount && name.isNotEmpty ? (name, _accountBalance ?? 0) : null,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), tooltip: 'Atrás', onPressed: _back),
        title: Text('Paso ${_index + 1} de ${steps.length}', style: context.text.titleSmall?.copyWith(color: p.muted)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (_index + 1) / steps.length),
              duration: const Duration(milliseconds: 250),
              builder: (_, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 4,
                borderRadius: BorderRadius.circular(4),
                backgroundColor: p.track,
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _page,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final s in steps)
                    ListView(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      children: [
                        Text(s.title, style: context.text.headlineSmall),
                        const SizedBox(height: 6),
                        Text(s.subtitle, style: context.text.bodyLarge?.copyWith(color: p.muted)),
                        const SizedBox(height: 24),
                        ...s.build(),
                      ],
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: InfoBanner(
                  color: context.colors.error,
                  icon: Icons.error_outline_rounded,
                  child: Text(_error!, style: TextStyle(color: context.colors.error)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: FilledButton(
                style: primaryButtonStyle,
                onPressed: _next,
                child: Text(_index == 0 ? 'Empezar' : (_index == steps.length - 1 ? 'Ver mi plan' : 'Siguiente')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- Pasos

  List<Widget> _intro() => [
        const Text('Te vamos a preguntar por tus ingresos y tus gastos fijos, y con eso armamos un presupuesto a tu medida.'),
        const SizedBox(height: 12),
        const Text('Si no sabes un valor, déjalo vacío y usamos un estimado típico. Al final puedes cambiar cualquier número.'),
        const SizedBox(height: 24),
        InfoBanner(
          color: context.colors.primary,
          icon: Icons.info_outline_rounded,
          child: const Text('Es una guía para organizarte, no una asesoría financiera.'),
        ),
      ];

  List<Widget> _ingresos() => [
        _MoneyField(
          label: 'Nómina neta mensual',
          helper: 'Obligatorio. Si tu sueldo varía, pon un mes normal.',
          value: _p.salary == 0 ? null : _p.salary,
          onChanged: (v) => _p.salary = v ?? 0,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int?>(
          initialValue: _p.payday,
          decoration: const InputDecoration(labelText: '¿Qué día te pagan?'),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('No sé / varía')),
            for (var d = 1; d <= 31; d++) DropdownMenuItem<int?>(value: d, child: Text('Día $d')),
          ],
          onChanged: (v) => _p.payday = v,
        ),
        const SizedBox(height: 12),
        _MoneyField(
          label: 'Ingresos extra (promedio al mes)',
          helper: 'Trabajos aparte, ventas… No se cuentan en el presupuesto.',
          value: _p.extras,
          onChanged: (v) => _p.extras = v,
        ),
      ];

  List<Widget> _vivienda() => [
        _Choices<Housing>(
          value: _p.housing,
          options: const {
            Housing.solo: 'Pago arriendo sin compartir',
            Housing.compartido: 'Comparto arriendo',
            Housing.familia: 'Vivo con mi familia',
            Housing.propia: 'Vivienda propia',
          },
          onChanged: (v) => setState(() => _p.housing = v),
        ),
        const SizedBox(height: 16),
        _MoneyField(
          key: ValueKey('vivienda-${_p.housing}'),
          label: switch (_p.housing) {
            Housing.solo => 'Arriendo al mes',
            Housing.compartido => 'Tu parte del arriendo',
            Housing.familia => 'Lo que aportas en la casa',
            Housing.propia => 'Cuota del crédito (si tienes)',
          },
          value: _p.housingAmount,
          onChanged: (v) => _p.housingAmount = v,
        ),
        if (_p.housing != Housing.familia)
          _MoneyField(
            label: _p.housing == Housing.compartido ? 'Tu parte de servicios' : 'Servicios (agua, luz, gas)',
            value: _p.utilities,
            onChanged: (v) => _p.utilities = v,
          ),
        _MoneyField(
          label: _p.housing == Housing.familia ? 'Mercado que compras aparte (si compras)' : 'Mercado del mes',
          value: _p.groceries,
          onChanged: (v) => _p.groceries = v,
        ),
      ];

  List<Widget> _estudio() => [
        _Choices<Study>(
          value: _p.study,
          options: const {
            Study.pagoMatricula: 'Estudio y pago la matrícula',
            Study.creditoOBeca: 'Estudio con crédito o beca',
            Study.pronto: 'Voy a empezar pronto',
            Study.ninguno: 'No estudio',
          },
          onChanged: (v) => setState(() => _p.study = v),
        ),
        if (_p.study == Study.pagoMatricula || _p.study == Study.pronto) ...[
          const SizedBox(height: 16),
          _Choices<TuitionPeriod>(
            value: _p.tuitionPeriod,
            options: const {
              TuitionPeriod.semestral: 'Pago por semestre',
              TuitionPeriod.anual: 'Pago por año',
              TuitionPeriod.mensual: 'Pago cada mes',
            },
            onChanged: (v) => setState(() => _p.tuitionPeriod = v),
          ),
          _MoneyField(
            label: switch (_p.tuitionPeriod) {
              TuitionPeriod.semestral => 'Valor de la matrícula por semestre',
              TuitionPeriod.anual => 'Valor de la matrícula por año',
              TuitionPeriod.mensual => 'Lo que pagas al mes',
            },
            value: _p.tuition,
            onChanged: (v) => _p.tuition = v,
          ),
        ],
      ];

  List<Widget> _transporte() => [
        _Choices<Transport>(
          value: _p.transport,
          options: const {
            Transport.publico: 'Transporte público',
            Transport.moto: 'Moto propia',
            Transport.carro: 'Carro propio',
            Transport.apps: 'Apps (Uber, DiDi…)',
            Transport.aPie: 'A pie o en bici',
          },
          onChanged: (v) => setState(() => _p.transport = v),
        ),
        if (_p.transport != Transport.aPie) ...[
          const SizedBox(height: 16),
          _MoneyField(
            key: ValueKey('transporte-${_p.transport}'),
            label: switch (_p.transport) {
              Transport.moto || Transport.carro => 'Gasolina al mes',
              Transport.apps => 'Apps y pasajes al mes',
              _ => 'Pasajes al mes',
            },
            helper: _p.transport == Transport.moto || _p.transport == Transport.carro
                ? 'SOAT y mantenimiento los calculamos aparte'
                : null,
            value: _p.transportAmount,
            onChanged: (v) => _p.transportAmount = v,
          ),
        ],
      ];

  List<Widget> _otrosFijos() => [
        _MoneyField(label: 'Celular (plan o recargas)', value: _p.phone, onChanged: (v) => _p.phone = v),
        _MoneyField(
          label: 'Cuotas de deudas al mes',
          helper: 'Suma tarjetas, créditos, celular a cuotas… Si no tienes, déjalo vacío.',
          value: _p.debtPayments == 0 ? null : _p.debtPayments,
          onChanged: (v) => _p.debtPayments = v ?? 0,
        ),
      ];

  List<Widget> _colchon() => [
        _Choices<Cushion>(
          value: _p.cushion,
          options: const {
            Cushion.nada: 'No tengo ahorro',
            Cushion.menosDeUnMes: 'Algo, menos de un mes de gastos',
            Cushion.unoATres: 'Entre 1 y 3 meses de gastos',
            Cushion.masDeTres: 'Más de 3 meses',
          },
          onChanged: (v) => setState(() => _p.cushion = v),
        ),
      ];

  List<Widget> _fugas() => [
        const Text('Puedes elegir varias. A esas les ponemos topes más bajitos.'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (leak, label) in const [
              (Leak.comidaFuera, '🍔 Comida fuera y domicilios'),
              (Leak.antojos, '☕ Antojos diarios'),
              (Leak.salidas, '🎉 Salidas'),
              (Leak.comprasOnline, '📦 Compras online'),
              (Leak.suscripciones, '📺 Suscripciones'),
            ])
              FilterChip(
                label: Text(label),
                selected: _p.leaks.contains(leak),
                onSelected: (on) => setState(() => on ? _p.leaks.add(leak) : _p.leaks.remove(leak)),
              ),
          ],
        ),
      ];

  List<Widget> _prioridad() => [
        _Choices<Priority>(
          value: _p.priority,
          options: const {
            Priority.controlar: 'Entender y controlar mis gastos',
            Priority.salirDeDeudas: 'Salir de deudas',
            Priority.equilibrio: 'Pagar deudas y ahorrar a la vez',
            Priority.ahorrarMeta: 'Ahorrar para una meta',
          },
          onChanged: (v) => setState(() => _p.priority = v),
        ),
      ];

  List<Widget> _cuenta() => [
        const Text('Así ya puedes empezar a registrar gastos. Puedes crear más cuentas después.'),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: _accountName,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nombre (ej. Nequi, Bancolombia)'),
          onChanged: (v) => _accountName = v,
        ),
        _MoneyField(label: 'Saldo que tienes hoy', value: _accountBalance, onChanged: (v) => _accountBalance = v),
      ];
}

class _Step {
  _Step(this.title, this.subtitle, this.build, {this.validate});
  final String title;
  final String subtitle;
  final List<Widget> Function() build;
  final String? Function()? validate;
}

/// Opciones de una sola elección, como tarjetas grandes fáciles de tocar.
class _Choices<T> extends StatelessWidget {
  const _Choices({required this.value, required this.options, required this.onChanged});
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        for (final MapEntry(key: option, value: label) in options.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: option == value ? c.primaryContainer : c.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                side: BorderSide(color: option == value ? c.primary : c.outlineVariant.withValues(alpha: 0.6)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(option),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Row(children: [
                    Expanded(
                      child: Text(
                        label,
                        style: context.text.bodyLarge?.copyWith(
                          color: option == value ? c.onPrimaryContainer : null,
                          fontWeight: option == value ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                    Icon(
                      option == value ? Icons.check_circle_rounded : Icons.circle_outlined,
                      color: option == value ? c.primary : c.outlineVariant,
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Campo de pesos con formato. Vacío = "no sé" (null).
class _MoneyField extends StatelessWidget {
  const _MoneyField({super.key, required this.label, required this.value, required this.onChanged, this.helper});
  final String label;
  final String? helper;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        initialValue: value == null ? '' : formatCopDigits(value!),
        keyboardType: TextInputType.number,
        inputFormatters: [CopInputFormatter()],
        style: const TextStyle(fontFeatures: tabularFigures),
        decoration: InputDecoration(labelText: label, prefixText: '\$ ', helperText: helper ?? 'Vacío = no sé', helperMaxLines: 2),
        onChanged: (v) => onChanged(parseCop(v)),
      ),
    );
  }
}
