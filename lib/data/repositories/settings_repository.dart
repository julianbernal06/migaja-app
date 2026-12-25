import 'package:gastos_hormiga/data/database.dart';

/// Almacén clave → valor genérico.
///
/// Las claves NO se usan sueltas por la app: cada funcionalidad las envuelve
/// en una clase con tipos (ej. `RoastPrefs`, `ProfilePrefs`), que es la única
/// que conoce sus claves. Así se evita que dos partes usen la misma clave o
/// que un error de tipeo pase desapercibido.
class SettingsRepository {
  SettingsRepository(this._db);
  final AppDatabase _db;

  Stream<Map<String, String>> watchAll() =>
      _db.select(_db.settings).watch().map((rows) => {for (final r in rows) r.key: r.value});

  Future<Map<String, String>> all() async => {for (final r in await _db.select(_db.settings).get()) r.key: r.value};

  Future<String?> get(String key) async =>
      (await (_db.select(_db.settings)..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> set(String key, String value) =>
      _db.into(_db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<void> remove(String key) => (_db.delete(_db.settings)..where((s) => s.key.equals(key))).go();
}
