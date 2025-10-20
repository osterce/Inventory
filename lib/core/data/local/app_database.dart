import 'package:drift/drift.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Users, Branches, AppTokens, Roles, UserBranches])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);
  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          // If upgrading from an older schema that lacks the new branch columns,
          // add them. Use try/catch because ALTER TABLE will fail if column exists.
          if (from < 5) {
            try {
              await customStatement('ALTER TABLE branches ADD COLUMN is_active INTEGER DEFAULT 1');
            } catch (_) {}
            try {
              await customStatement('ALTER TABLE branches ADD COLUMN created_at TEXT');
            } catch (_) {}
            try {
              await customStatement('ALTER TABLE branches ADD COLUMN updated_at TEXT');
            } catch (_) {}
          }
          // If upgrading to schema 6, add is_active to roles
          if (from < 6) {
            try {
              await customStatement('ALTER TABLE roles ADD COLUMN is_active INTEGER DEFAULT 1');
            } catch (_) {}
          }
          // If upgrading to schema 7, add pending_remote_insert to users
          if (from < 7) {
            try {
              await customStatement('ALTER TABLE users ADD COLUMN pending_remote_insert INTEGER DEFAULT 0');
            } catch (_) {}
          }
        },
        // Ensure critical columns exist even if the DB was copied or the app was
        // reinstalled without running migrations. This runs on every open and
        // safely attempts to add missing columns (errors are ignored).
        beforeOpen: (details) async {
          try {
            await customStatement('ALTER TABLE users ADD COLUMN pending_remote_insert INTEGER DEFAULT 0');
          } catch (_) {}
        },
      );

  // Users DAO (generated data class is User)
  Future<List<User>> getAllUsers() => select(users).get();
  Stream<List<User>> watchAllUsers() => select(users).watch();
  Future<void> insertUser(Insertable<User> user) => into(users).insert(user);
  Future<void> insertOrUpdateUser(Insertable<User> user) async {
    await into(users).insertOnConflictUpdate(user);
  }

  Future<User?> getUserByEmail(String email) async {
    return await (select(users)..where((u) => u.email.equals(email))).getSingleOrNull();
  }

  Future<User?> getUserById(String id) async {
    return await (select(users)..where((u) => u.id.equals(id))).getSingleOrNull();
  }

  // Branches DAO (generated type is 'Branche')
  Future<List<Branche>> getAllBranches() => select(branches).get();
  Stream<List<Branche>> watchAllBranches() => select(branches).watch();
  Future<void> insertBranch(Insertable<Branche> branch) => into(branches).insert(branch);
  Future<void> insertOrUpdateBranch(Insertable<Branche> branch) async {
    await into(branches).insertOnConflictUpdate(branch);
  }

  Future<void> deleteBranch(String id) async {
    await (delete(branches)..where((t) => t.id.equals(id))).go();
  }

  // Roles DAO (generated type Role)
  Future<List<Role>> getAllRoles() => select(roles).get();
  Stream<List<Role>> watchAllRoles() => select(roles).watch();
  Future<void> insertRole(Insertable<Role> role) => into(roles).insert(role);
  Future<void> insertOrUpdateRole(Insertable<Role> role) async {
    await into(roles).insertOnConflictUpdate(role);
  }

  Future<Role?> getRoleById(String id) async {
    return await (select(roles)..where((r) => r.id.equals(id))).getSingleOrNull();
  }

  // UserBranches DAO (generated data class is UserBranche)
  Future<List<UserBranche>> getAllUserBranches() => select(userBranches).get();
  Future<void> insertUserBranch(Insertable<UserBranche> ub) => into(userBranches).insert(ub);
  Future<void> insertOrUpdateUserBranch(Insertable<UserBranche> ub) async {
    await into(userBranches).insertOnConflictUpdate(ub);
  }
  Future<void> deleteUserBranch(String userId, String branchId) async {
    await (delete(userBranches)..where((t) => t.userId.equals(userId) & t.branchId.equals(branchId))).go();
  }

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
