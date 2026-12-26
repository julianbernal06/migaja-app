import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_hormiga/data/app_repositories.dart';
import 'package:gastos_hormiga/data/database.dart';
import 'package:gastos_hormiga/features/wizard/budget_planner.dart';
import 'package:gastos_hormiga/features/wizard/budget_profile.dart';
import 'package:gastos_hormiga/features/wizard/plan_applier.dart';
import 'package:gastos_hormiga/features/wizard/profile_prefs.dart';

/// Perfil de ejemplo: vive con la familia, tiene moto, paga matrícula y tiene deudas.
BudgetProfile perfilEjemplo() => BudgetProfile()
  ..salary = 2750000
  ..payday = 30
  ..housing = Housing.familia
  ..housingAmount = 900000
  ..study = Study.pagoMatricula
  ..tuition = 2500000
  ..tuitionPeriod = TuitionPeriod.semestral
  ..transport = Transport.moto
  ..transportAmount = 160000
  ..phone = 50000
  ..debtPayments = 500000
  ..cushion = Cushion.unoATres
  ..leaks = {Leak.comprasOnline, Leak.antojos, Leak.comidaFuera}
  ..priority = Priority.controlar;

PlanLine linea(BudgetPlan p, String name) => p.lines.firstWhere((l) => l.name == name);

void main() {
  group('planBudget', () {
    test('perfil de ejemplo: fijos, apartados y flexibles', () {
      final plan = planBudget(perfilEjemplo());

      expect(linea(plan, 'Aporte a la casa').amount, 900000);
      expect(linea(plan, 'Deudas').amount, 500000);
      expect(linea(plan, 'Moto').amount, 160000);
      expect(linea(plan, 'Apartado moto').kind, LineKind.apartado);
      // 2.500.000 / 6 = 416.667 → se redondea hacia arriba a 420.000
      expect(linea(plan, 'Universidad').amount, 420000);
      expect(linea(plan, 'Universidad').kind, LineKind.apartado);
      // vive con la familia: no hay servicios ni arriendo aparte
      expect(plan.lines.where((l) => l.name == 'Arriendo' || l.name == 'Servicios Públicos'), isEmpty);

      expect(plan.feasible, isTrue);
      expect(plan.assigned, plan.salary, reason: 'el plan reparte exactamente la nómina');
      expect(linea(plan, 'Antojos').kind, LineKind.hormigaCap);
      expect(linea(plan, 'Ahorro').amount, greaterThan(0));
    });

    test('las fugas reciben menos y eso va al ahorro', () {
      final conFugas = planBudget(perfilEjemplo());
      final sinFugas = planBudget(perfilEjemplo()..leaks = {});
      expect(linea(conFugas, 'Comida fuera').amount, lessThan(linea(sinFugas, 'Comida fuera').amount));
      expect(linea(conFugas, 'Antojos').amount, lessThan(linea(sinFugas, 'Antojos').amount));
      expect(linea(conFugas, 'Ahorro').amount, greaterThan(linea(sinFugas, 'Ahorro').amount));
      expect(linea(conFugas, 'Comida fuera').reason, contains('30%'));
    });

    test('sin colchón se ahorra más; con prioridad de deudas hay abono extra', () {
      final base = planBudget(perfilEjemplo());
      final sinColchon = planBudget(perfilEjemplo()..cushion = Cushion.nada);
      expect(linea(sinColchon, 'Ahorro').amount, greaterThan(linea(base, 'Ahorro').amount));

      final deudas = planBudget(perfilEjemplo()..priority = Priority.salirDeDeudas);
      expect(linea(deudas, 'Deudas').amount, greaterThan(500000));
      expect(linea(deudas, 'Deudas').reason, contains('abono'));
      expect(deudas.extrasAdvice, contains('deuda'));
    });

    test('"no sé" usa estimados y los marca', () {
      final plan = planBudget(BudgetProfile()
        ..salary = 3000000
        ..housing = Housing.solo
        ..transport = Transport.publico);
      expect(linea(plan, 'Arriendo').estimated, isTrue);
      expect(linea(plan, 'Arriendo').amount, 900000); // 30%
      expect(linea(plan, 'Servicios Públicos').estimated, isTrue);
      expect(linea(plan, 'Mercado').estimated, isTrue);
      expect(plan.assigned, 3000000);
    });

    test('fijos mayores que la nómina: alerta y sin flexibles', () {
      final plan = planBudget(BudgetProfile()
        ..salary = 1500000
        ..housing = Housing.solo
        ..housingAmount = 1200000
        ..debtPayments = 600000);
      expect(plan.feasible, isFalse);
      expect(plan.warnings.first, contains('mayores que tu nómina'));
      expect(plan.group(PlanGroup.flexibles), isEmpty);
    });

    test('alertas de vivienda cara y deudas altas', () {
      final plan = planBudget(BudgetProfile()
        ..salary = 2000000
        ..housing = Housing.solo
        ..housingAmount = 900000
        ..utilities = 100000
        ..groceries = 200000
        ..debtPayments = 650000);
      expect(plan.warnings.join(' '), allOf(contains('40%'), contains('30%')));
    });

    test('matrícula sin valor genera aviso', () {
      final plan = planBudget(perfilEjemplo()..tuition = null);
      expect(plan.warnings.join(' '), contains('matrícula'));
      expect(plan.lines.where((l) => l.name == 'Universidad'), isEmpty);
    });

    test('nunca reparte más que la nómina, con muchos perfiles', () {
      for (final salario in [1300000, 2000000, 2750000, 4500000, 9000000]) {
        for (final h in Housing.values) {
          for (final t in Transport.values) {
            for (final pr in Priority.values) {
              final plan = planBudget(BudgetProfile()
                ..salary = salario
                ..housing = h
                ..transport = t
                ..priority = pr
                ..debtPayments = salario ~/ 10
                ..leaks = {Leak.antojos, Leak.comidaFuera});
              if (!plan.feasible) continue;
              expect(plan.assigned, lessThanOrEqualTo(salario), reason: '$salario $h $t $pr');
              expect(plan.lines.every((l) => l.amount > 0), isTrue);
            }
          }
        }
      }
    });

    test('el perfil se guarda y se lee igual', () {
      final p = perfilEjemplo();
      final leido = BudgetProfile.decode(p.encode());
      expect(leido.encode(), p.encode());
      expect(BudgetProfile.decode('basura').salary, 0);
    });
  });

  group('applyPlan', () {
    late AppDatabase db;
    late AppRepositories repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = AppRepositories(db);
    });
    tearDown(() => db.close());

    test('crea categorías, topes, cuentas y guarda el perfil; repetirlo no duplica', () async {
      final profile = perfilEjemplo();
      final plan = planBudget(profile);
      for (var i = 0; i < 2; i++) {
        await applyPlan(repo, plan, profile, accountsToCreate: {'Ahorro', 'Universidad'}, mainAccount: ('Nequi', 100000));
      }

      final cats = await db.select(db.categories).get();
      expect(cats.map((c) => c.name), containsAll(['Aporte a la casa', 'Moto', 'Deudas', 'Comida fuera', 'Compras online']));
      expect(cats.where((c) => c.name == 'Comida fuera'), hasLength(1));

      final budgets = await repo.budgets.all();
      expect(budgets.where((b) => b.expenseType == ExpenseType.hormiga).single.amount, linea(plan, 'Antojos').amount);
      // los apartados y el ahorro NO son topes de gasto
      final universidad = cats.where((c) => c.name == 'Universidad').single;
      expect(budgets.where((b) => b.categoryId == universidad.id), isEmpty);

      final cuentas = (await db.select(db.accounts).get()).map((a) => a.name).toList();
      expect(cuentas..sort(), ['Ahorro', 'Nequi', 'Universidad']);

      final prefs = ProfilePrefs.fromSettings(await repo.settings.all());
      expect(prefs.payday, 30);
      expect(prefs.wizardState, WizardState.done);
      expect(prefs.salary, 2750000);
    });

    test('marca fijos y apartados, y quita categorías de fábrica que nadie usa', () async {
      // "Ocio" tiene un gasto y "Internet" un tope puesto a mano: se respetan.
      final nequi = await repo.accounts.add('Nequi', 0);
      final ocio = (await repo.categories.byName('Ocio'))!.id;
      final internet = (await repo.categories.byName('Internet'))!.id;
      await repo.movements.save(kind: MovementKind.expense, amount: 20000, date: DateTime(2026, 12, 1), accountId: nequi,
          categoryId: ocio, expenseType: ExpenseType.variable, title: 'Cine');
      await repo.budgets.set(categoryId: internet, amount: 70000);

      final profile = perfilEjemplo();
      final plan = planBudget(profile);
      await applyPlan(repo, plan, profile, accountsToCreate: {'Ahorro', 'Universidad'});

      final budgets = await repo.budgets.all();
      final cats = {for (final c in await db.select(db.categories).get()) c.name: c};
      bool fijo(String nombre) => budgets.firstWhere((b) => b.categoryId == cats[nombre]!.id).fixed;
      expect(fijo('Aporte a la casa'), isTrue);
      expect(fijo('Deudas'), isTrue);
      expect(fijo('Comida fuera'), isFalse);

      final cuentas = {for (final a in await repo.accounts.active()) a.name: a.reserved};
      expect(cuentas, {'Nequi': false, 'Ahorro': true, 'Universidad': true});

      // Quitadas: sin uso y fuera del plan. Conservadas: en el plan, usadas o con tope.
      final activas = {for (final c in cats.values) if (!c.archived) c.name};
      expect(activas, isNot(contains('Alimentación')));
      expect(activas, isNot(contains('Arriendo')));
      expect(activas, isNot(contains('Transporte')));
      expect(activas, containsAll(['Universidad', 'Ocio', 'Internet', 'Comida fuera', 'Moto']));
    });

    test('reactiva una categoría archivada con el mismo nombre', () async {
      final id = await repo.categories.add('Comida fuera', 'comida', 0xFF000000);
      final nequi = await repo.accounts.add('Nequi', 0);
      await repo.movements.save(kind: MovementKind.expense, amount: 1000, date: DateTime.now(), accountId: nequi,
          categoryId: id, expenseType: ExpenseType.variable, title: 'x');
      await repo.categories.remove(id); // queda archivada
      await applyPlan(repo, planBudget(perfilEjemplo()), perfilEjemplo());
      expect((await repo.categories.byId(id))!.archived, isFalse);
    });
  });
}
