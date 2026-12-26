import 'package:drift/drift.dart';
import 'package:gastos_hormiga/data/database.dart';

class AccountsRepository {
  AccountsRepository(this._db);
  final AppDatabase _db;

  Stream<List<Account>> watch({bool includeArchived = false}) => _query(includeArchived).watch();

  Future<List<Account>> active() => _query(false).get();

  SimpleSelectStatement<$AccountsTable, Account> _query(bool includeArchived) {
    final q = _db.select(_db.accounts)..orderBy([(a) => OrderingTerm.asc(a.id)]);
    if (!includeArchived) q.where((a) => a.archived.equals(false));
    return q;
  }

  /// Cuenta activa con ese nombre (sin importar mayúsculas), si existe.
  Future<Account?> activeByName(String name) async {
    final lower = name.toLowerCase();
    return (await active()).where((a) => a.name.toLowerCase() == lower).firstOrNull;
  }

  /// [reserved]: cuenta de apartado o ahorro (no cuenta como disponible).
  Future<int> add(String name, int initialBalance, {bool reserved = false}) => _db.into(_db.accounts).insert(
        AccountsCompanion.insert(name: name, initialBalance: Value(initialBalance), reserved: Value(reserved)),
      );

  Future<void> setReserved(int id, bool reserved) =>
      (_db.update(_db.accounts)..where((a) => a.id.equals(id))).write(AccountsCompanion(reserved: Value(reserved)));

  /// Sin movimientos se borra; con movimientos se archiva para no perder
  /// historial. Devuelve `true` si se archivó.
  Future<bool> remove(int id) {
    return _db.transaction(() async {
      final used = await (_db.select(_db.movements)
            ..where((m) => m.accountId.equals(id) | m.toAccountId.equals(id))
            ..limit(1))
          .getSingleOrNull();
      if (used == null) {
        await (_db.delete(_db.accounts)..where((a) => a.id.equals(id))).go();
        return false;
      }
      await (_db.update(_db.accounts)..where((a) => a.id.equals(id)))
          .write(const AccountsCompanion(archived: Value(true)));
      return true;
    });
  }

  /// Saldo de cada cuenta activa (accountId → pesos), calculado en SQL:
  /// saldo inicial + ingresos − gastos − transferencias que salen
  /// + transferencias que llegan. Se actualiza solo con cada cambio.
  ///
  /// Equivale a `computeBalances` (domain/finance.dart); un test lo verifica.
  Stream<Map<int, int>> watchBalances() => _balancesQuery().watch().map(_toMap);

  Future<Map<int, int>> balances() async => _toMap(await _balancesQuery().get());

  Selectable<QueryRow> _balancesQuery() => _db.customSelect(
        '''
        SELECT a.id AS id,
          a.initial_balance
          + COALESCE((SELECT SUM(CASE WHEN m.kind = 'income' THEN m.amount ELSE -m.amount END)
                      FROM movements m WHERE m.account_id = a.id), 0)
          + COALESCE((SELECT SUM(m.amount)
                      FROM movements m WHERE m.kind = 'transfer' AND m.to_account_id = a.id), 0)
          AS balance
        FROM accounts a
        WHERE a.archived = 0
        ''',
        readsFrom: {_db.accounts, _db.movements},
      );

  static Map<int, int> _toMap(List<QueryRow> rows) =>
      {for (final r in rows) r.read<int>('id'): r.read<int>('balance')};
}
