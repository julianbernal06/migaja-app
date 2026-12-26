# Gastos Hormiga

App móvil (Android / iOS) para controlar gastos personales y presupuesto, con
foco en los **gastos hormiga**: esos pequeños gastos diarios que se acumulan.

- Cuentas, ingresos (nómina / extra), gastos y transferencias.
- Categorías propias y presupuesto mensual por categoría + tope de antojos.
- Asistente que arma un presupuesto personalizado con unas preguntas.
- Cierre de mes con veredicto y ajustes sugeridos.
- Comentarios graciosos al registrar gastos (con nivel de picante).
- Todo offline: los datos viven solo en el celular, sin cuentas ni servidor.

## Cómo correrla

```bash
flutter pub get
dart run build_runner build   # genera el código de Drift (*.g.dart)
flutter run
```

## Tests

```bash
flutter analyze               # debe quedar en "No issues found!"
flutter test                  # unitarios, base de datos, migraciones e interfaz
```

Los tests de base de datos usan SQLite en memoria (no necesitan emulador).

## Estructura

```
lib/
  main.dart                 Arranque y manejo global de errores
  app/                      App (tema, idioma) y providers compartidos
  core/                     Utilidades puras: dinero, fechas, reloj, errores
  domain/                   Cálculos de dinero puros (saldos, topes, resumen)
  data/
    database.dart           Tablas y migraciones (Drift)
    app_repositories.dart   Punto de entrada a los datos
    repositories/           Un repositorio por dominio
  shared/                   Tema, diálogos, íconos de categorías, guard()
  features/<funcionalidad>/ Pantallas + lógica + providers de cada una:
    dashboard, movements, accounts, categories, budget,
    wizard (asistente), review (cierre de mes), roast (comentarios)
drift_schemas/              Foto del esquema de cada versión de la base
test/                       Misma estructura que lib/ (+ drift/ y flows/)
```

Las dependencias van en una sola dirección:
`features → app/shared → data/domain → core`. La lógica de negocio
(planificador, motor de comentarios, cierre de mes, cálculos) son funciones
puras sin Flutter ni base de datos, para poder probarlas fácil.

## Convenciones

- **Dinero**: siempre `int` en pesos (nunca `double`). Formatear con
  `formatCop` / `formatCopDigits`, leer con `parseCop`.
- **Hora actual**: pedirla a `clockProvider`, nunca `DateTime.now()` en la
  lógica. Así los tests pueden fijar "hoy".
- **Datos**: la interfaz usa `reposProvider` (nunca la base directo).
- **Ajustes**: cada funcionalidad tiene su clase de preferencias con tipos
  (`RoastPrefs`, `ProfilePrefs`, `ReviewPrefs`) y es la única que conoce sus
  claves.
- **Errores**: las acciones del usuario pasan por `guard` / `guardOk`. Los
  errores esperados se lanzan como `ValidationException` con un mensaje en
  español que se muestra tal cual.
- **Imports**: siempre `package:gastos_hormiga/...`.
- **Diseño**: la app tiene tema claro y oscuro (`shared/theme.dart`). Nunca
  usar colores fijos como `Colors.red`: los colores con significado (gasto,
  ingreso, alerta, hormiga) se piden con `context.palette` y los de Material
  con `context.colors`. Las pantallas se arman con los componentes de
  `shared/widgets.dart` (`SheetBody`, `SectionHeader`, `IconBadge`,
  `BudgetBar`, `AmountText`, `InfoBanner`, `StatBlock`, `EmptyState`).
  `test/flows/theme_test.dart` recorre las pantallas en oscuro y falla ante
  cualquier desborde.

## Cambiar la base de datos

1. Modificar las tablas en `lib/data/database.dart`.
2. Subir `schemaVersion` y agregar el paso `fromNToM` en `onUpgrade`.
3. Correr:
   ```bash
   dart run build_runner build
   dart run drift_dev make-migrations
   ```
   Esto guarda la foto del esquema nuevo en `drift_schemas/` y regenera
   `database.steps.dart` y los helpers de `test/drift/`.
4. Correr `flutter test test/drift`: verifica que cada migración produce
   exactamente el esquema esperado. Si la migración transforma datos
   existentes, agregar un test de integridad en `migration_test.dart`.

Nunca editar ni borrar un archivo de `drift_schemas/`: son el historial que
permite migrar a quien tenga una versión vieja de la app.

## Pendiente para compartir la app

- Cambiar el identificador `com.example.gastos_hormiga`.
- Ícono y nombre de la app.
- APK firmado de producción.
