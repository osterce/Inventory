import 'package:drift/drift.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Users, Branches, AppTokens])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 2;

  // Users DAO
  Future<List<User>> getAllUsers() => select(users).get();
  Stream<List<User>> watchAllUsers() => select(users).watch();
  Future<void> insertUser(Insertable<User> user) => into(users).insert(user);
  Future<void> insertOrUpdateUser(Insertable<User> user) async {
    await into(users).insertOnConflictUpdate(user);
  }

  Future<User?> getUserByEmail(String email) async {
    return await (select(users)..where((u) => u.email.equals(email))).getSingleOrNull();
  }

  // Branches DAO (note: generated type is 'Branche')
  Future<List<Branche>> getAllBranches() => select(branches).get();
  Stream<List<Branche>> watchAllBranches() => select(branches).watch();
  Future<void> insertBranch(Insertable<Branche> branch) => into(branches).insert(branch);

  // Tokens helpers
  Future<void> insertOrUpdateToken(String key, String? value) async {
    await into(appTokens).insertOnConflictUpdate(AppTokensCompanion(
      key: Value(key),
      value: Value(value),
    ));
  }

  Future<String?> getToken(String key) async {
    final row = await (select(appTokens)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> clearToken(String key) async {
    await (delete(appTokens)..where((t) => t.key.equals(key))).go();
  }
}
