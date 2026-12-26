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

## Compartir la app (Android)

La app se llama **Migaja** y su identificador es `co.gastoshormiga.app`.
**No cambiar el identificador**: con otro, quienes ya la tienen instalada no
recibirían las actualizaciones.

### Generar el APK

1. Subir la versión en `pubspec.yaml` (`version: 1.0.1+2`): el número después
   del `+` debe aumentar en cada entrega o Android no deja actualizar.
2. Compilar:
   ```bash
   flutter build apk --release --split-per-abi
   ```
3. Compartir `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
   (sirve para prácticamente todos los celulares desde 2017). Para celulares
   muy viejos está `app-armeabi-v7a-release.apk`.

Quien lo instale debe permitir "instalar apps desconocidas" para la app desde
la que abre el archivo (WhatsApp, Drive, Archivos...). Requiere Android 7.0+.
La app no pide permiso de internet: los datos nunca salen del celular.

### Llave de firma

- El APK de producción se firma con una llave que vive **fuera del repo**
  (por ejemplo `C:\Users\<tu-usuario>\.keys\migaja-upload.jks`); su ruta y
  contraseña van en `android/key.properties` (ignorado por Git):
  ```properties
  storeFile=C:/Users/<tu-usuario>/.keys/migaja-upload.jks
  storePassword=...
  keyAlias=upload
  keyPassword=...
  ```
- **Haz copia de la llave y de la contraseña** (ej. en tu gestor de
  contraseñas o en una memoria USB). Si se pierden, no se pueden publicar
  actualizaciones: habría que pedir a todos desinstalar y perder sus datos.
- Sin `key.properties` (ej. en CI) el build usa la llave de depuración: compila,
  pero ese APK no sirve para compartir.

### Versión de desarrollo

`flutter run` instala **Migaja (dev)** (`co.gastoshormiga.app.dev`), aparte de
la versión real y con sus propios datos, así se pueden tener las dos.

### Ícono

Se dibuja con código en `tool/icon/generate_icon_test.dart`. Para cambiarlo:

```bash
flutter test tool/icon/generate_icon_test.dart
dart run flutter_launcher_icons
```

### iOS

La configuración (nombre, identificador e ícono) ya está, pero compilar para
iPhone requiere una Mac con Xcode y una cuenta de Apple Developer.
