import 'package:drift/drift.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Users, Branches, AppTokens, Roles, UserBranches, Warehouses, Products, Inventory, Employees, EmployeeWarehouses, WarehouseBranches, Transfers])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);
  @override
  int get schemaVersion => 13;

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
          // If upgrading to schema 8, ensure warehouses table exists
          if (from < 8) {
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS warehouses (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT,
                branch_id TEXT NOT NULL,
                is_active INTEGER DEFAULT 1,
                created_at TEXT,
                updated_at TEXT
              );''');
            } catch (_) {}
          }
          // If upgrading to schema 9, add products, inventory, employees and the
          // join table employee_warehouses.
          if (from < 9) {
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS products (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT,
                price REAL DEFAULT 0,
                sku TEXT,
                is_active INTEGER DEFAULT 1,
                created_at TEXT,
                updated_at TEXT
              );''');
            } catch (_) {}
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS inventory (
                id TEXT PRIMARY KEY,
                product_id TEXT NOT NULL,
                warehouse_id TEXT NOT NULL,
                quantity INTEGER DEFAULT 0,
                updated_at TEXT
              );''');
            } catch (_) {}
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS employees (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                email TEXT NOT NULL,
                role_id TEXT,
                branch_id TEXT NOT NULL,
                is_active INTEGER DEFAULT 1,
                created_at TEXT,
                updated_at TEXT
              );''');
            } catch (_) {}
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS employee_warehouses (
                employee_id TEXT NOT NULL,
                warehouse_id TEXT NOT NULL,
                PRIMARY KEY (employee_id, warehouse_id)
              );''');
            } catch (_) {}
          }
          // If upgrading to schema 10, create the new warehouse_branches join
          // table to support many-to-many mappings between warehouses and
          // branches.
          if (from < 10) {
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS warehouse_branches (
                warehouse_id TEXT NOT NULL,
                branch_id TEXT NOT NULL,
                PRIMARY KEY (warehouse_id, branch_id)
              );''');
            } catch (_) {}
            // Migrate existing branch_id values from warehouses into the
            // new warehouse_branches table so relationships are preserved.
            try {
              await customStatement('''INSERT OR IGNORE INTO warehouse_branches (warehouse_id, branch_id)
                SELECT id, branch_id FROM warehouses WHERE branch_id IS NOT NULL AND branch_id <> '';
              ''');
            } catch (_) {}
          }
          // If upgrading to schema 11, add sales and sale_items tables
          if (from < 11) {
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS sales (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                branch_id TEXT NOT NULL,
                warehouse_id TEXT NOT NULL,
                total REAL DEFAULT 0,
                status TEXT DEFAULT 'draft',
                created_at TEXT,
                updated_at TEXT
              );''');
            } catch (_) {}
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS sale_items (
                sale_id TEXT NOT NULL,
                product_id TEXT NOT NULL,
                quantity INTEGER DEFAULT 0,
                price REAL DEFAULT 0,
                PRIMARY KEY (sale_id, product_id)
              );''');
            } catch (_) {}
          }
          // If upgrading to schema 12, add payment_method to sales
          if (from < 12) {
            try {
              await customStatement("ALTER TABLE sales ADD COLUMN payment_method TEXT");
            } catch (_) {}
          }
          // If upgrading to schema 13, create transfers table to record
          // inventory movements between warehouses.
          if (from < 13) {
            try {
              await customStatement('''CREATE TABLE IF NOT EXISTS transfers (
                id TEXT PRIMARY KEY,
                product_id TEXT NOT NULL,
                from_warehouse_id TEXT NOT NULL,
                to_warehouse_id TEXT NOT NULL,
                quantity INTEGER DEFAULT 0,
                user_id TEXT,
                remote_id TEXT,
                created_at TEXT
              );''');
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
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS warehouses (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT,
                branch_id TEXT NOT NULL,
                is_active INTEGER DEFAULT 1,
                created_at TEXT,
                updated_at TEXT
              );''');
          } catch (_) {}
          // Ensure new tables exist as well
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS products (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT,
                price REAL DEFAULT 0,
                sku TEXT,
                is_active INTEGER DEFAULT 1,
                created_at TEXT,
                updated_at TEXT
              );''');
          } catch (_) {}
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS inventory (
                id TEXT PRIMARY KEY,
                product_id TEXT NOT NULL,
                warehouse_id TEXT NOT NULL,
                quantity INTEGER DEFAULT 0,
                updated_at TEXT
              );''');
          } catch (_) {}
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS employees (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                email TEXT NOT NULL,
                role_id TEXT,
                branch_id TEXT NOT NULL,
                is_active INTEGER DEFAULT 1,
                created_at TEXT,
                updated_at TEXT
              );''');
          } catch (_) {}
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS employee_warehouses (
                employee_id TEXT NOT NULL,
                warehouse_id TEXT NOT NULL,
                PRIMARY KEY (employee_id, warehouse_id)
              );''');
          } catch (_) {}
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS warehouse_branches (
                warehouse_id TEXT NOT NULL,
                branch_id TEXT NOT NULL,
                PRIMARY KEY (warehouse_id, branch_id)
              );''');
          } catch (_) {}
          // Ensure sales tables exist as well
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS sales (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                branch_id TEXT NOT NULL,
                warehouse_id TEXT NOT NULL,
                total REAL DEFAULT 0,
                status TEXT DEFAULT 'draft',
                created_at TEXT,
                updated_at TEXT,
                payment_method TEXT
              );''');
          } catch (_) {}
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS sale_items (
                sale_id TEXT NOT NULL,
                product_id TEXT NOT NULL,
                quantity INTEGER DEFAULT 0,
                price REAL DEFAULT 0,
                PRIMARY KEY (sale_id, product_id)
              );''');
          } catch (_) {}
          // Ensure transfers table exists on open as well
          try {
            await customStatement('''CREATE TABLE IF NOT EXISTS transfers (
                id TEXT PRIMARY KEY,
                product_id TEXT NOT NULL,
                from_warehouse_id TEXT NOT NULL,
                to_warehouse_id TEXT NOT NULL,
                quantity INTEGER DEFAULT 0,
                user_id TEXT,
                remote_id TEXT,
                created_at TEXT
              );''');
          } catch (_) {}
          // If the transfers table existed from an older install, attempt to add remote_id column
          try {
            await customStatement('ALTER TABLE transfers ADD COLUMN remote_id TEXT');
          } catch (_) {}
          // If the join table is empty but the warehouses table still has
          // branch_id values (legacy), copy them over to the join table.
          try {
            await customStatement('''INSERT OR IGNORE INTO warehouse_branches (warehouse_id, branch_id)
              SELECT id, branch_id FROM warehouses WHERE branch_id IS NOT NULL AND branch_id <> ''
              AND NOT EXISTS (SELECT 1 FROM warehouse_branches wb WHERE wb.warehouse_id = warehouses.id);
            ''');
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

  // Warehouses helpers (raw SQL helpers to avoid referencing generated Drift types
  // before build_runner has been executed). These return Map<String, dynamic>
  // records that the local datasource maps to domain entities.
  Future<List<Map<String, dynamic>>> getAllWarehousesRaw() async {
    final rows = await customSelect('SELECT id, name, description, branch_id, is_active, created_at, updated_at FROM warehouses').get();
    return rows.map((r) => r.data).toList();
  }

  Future<Map<String, dynamic>?> getWarehouseByIdRaw(String id) async {
    final wid = id.replaceAll("'", "''");
    final rows = await customSelect("SELECT id, name, description, branch_id, is_active, created_at, updated_at FROM warehouses WHERE id = '$wid'").get();
    if (rows.isEmpty) return null;
    return rows.first.data;
  }

  Future<List<Map<String, dynamic>>> getWarehousesByBranchIdRaw(String branchId) async {
    final bid = branchId.replaceAll("'", "''");
    final rows = await customSelect("SELECT id, name, description, branch_id, is_active, created_at, updated_at FROM warehouses WHERE branch_id = '$bid'").get();
    return rows.map((r) => r.data).toList();
  }

  Future<void> insertOrUpdateWarehouseRaw(Map<String, dynamic> row) async {
    // Use INSERT OR REPLACE for simplicity (will replace the row with same PK)
    final id = row['id']?.toString() ?? '';
    final name = (row['name'] as String?)?.replaceAll("'", "''") ?? '';
    final description = (row['description'] as String?)?.replaceAll("'", "''") ?? '';
    final branchId = (row['branch_id'] as String?)?.replaceAll("'", "''") ?? '';
    final isActive = (row['is_active'] == null) ? 1 : ((row['is_active'] as bool) ? 1 : 0);
    final createdAt = row['created_at'] != null ? (row['created_at'] as String) : null;
    final updatedAt = row['updated_at'] != null ? (row['updated_at'] as String) : null;
  final sql = "INSERT OR REPLACE INTO warehouses (id, name, description, branch_id, is_active, created_at, updated_at) VALUES ('$id', '$name', '$description', '$branchId', $isActive, ${createdAt != null ? "'$createdAt'" : 'NULL'}, ${updatedAt != null ? "'$updatedAt'" : 'NULL'});";
    try {
      await customStatement(sql);
    } catch (_) {}
  }

  Future<void> deleteWarehouseRaw(String id) async {
    try {
      final wid = id.replaceAll("'", "''");
      await customStatement("DELETE FROM warehouses WHERE id = '$wid'");
    } catch (_) {}
  }

  // WarehouseBranches helpers
  Future<List<Map<String, dynamic>>> getAllWarehouseBranchesRaw() async {
    final rows = await customSelect('SELECT warehouse_id, branch_id FROM warehouse_branches').get();
    return rows.map((r) => r.data).toList();
  }

  Future<void> insertOrUpdateWarehouseBranchRaw(String warehouseId, String branchId) async {
    final wid = warehouseId.replaceAll("'", "''");
    final bid = branchId.replaceAll("'", "''");
    final sql = "INSERT OR REPLACE INTO warehouse_branches (warehouse_id, branch_id) VALUES ('$wid', '$bid');";
    try {
      await customStatement(sql);
    } catch (_) {}
  }

  Future<void> deleteWarehouseBranchRaw(String warehouseId, String branchId) async {
    final wid = warehouseId.replaceAll("'", "''");
    final bid = branchId.replaceAll("'", "''");
    try {
      await customStatement("DELETE FROM warehouse_branches WHERE warehouse_id = '$wid' AND branch_id = '$bid'");
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getBranchesForWarehouseRaw(String warehouseId) async {
    final wid = warehouseId.replaceAll("'", "''");
    final rows = await customSelect("SELECT b.* FROM branches b JOIN warehouse_branches wb ON b.id = wb.branch_id WHERE wb.warehouse_id = '$wid'").get();
    return rows.map((r) => r.data).toList();
  }

  Future<List<Map<String, dynamic>>> getWarehousesForBranchRaw(String branchId) async {
    final bid = branchId.replaceAll("'", "''");
    final rows = await customSelect("SELECT w.* FROM warehouses w JOIN warehouse_branches wb ON w.id = wb.warehouse_id WHERE wb.branch_id = '$bid'").get();
    return rows.map((r) => r.data).toList();
  }

  // Transfers helper
  Future<void> insertTransferRaw(Map<String, dynamic> row) async {
    try {
      final id = row['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString();
      final productId = (row['product_id'] as String?)?.replaceAll("'", "''") ?? '';
      final fromWid = (row['from_warehouse_id'] as String?)?.replaceAll("'", "''") ?? '';
      final toWid = (row['to_warehouse_id'] as String?)?.replaceAll("'", "''") ?? '';
      final quantity = (row['quantity'] is num) ? (row['quantity'] as num).toInt() : int.tryParse(row['quantity']?.toString() ?? '0') ?? 0;
      final userId = (row['user_id'] as String?)?.replaceAll("'", "''") ?? '';
      final remoteId = (row['remote_id'] as String?)?.replaceAll("'", "''") ?? '';
      final createdAt = row['created_at'] != null ? (row['created_at'] as String) : null;
      final sql = "INSERT INTO transfers (id, product_id, from_warehouse_id, to_warehouse_id, quantity, user_id, remote_id, created_at) VALUES ('$id', '$productId', '$fromWid', '$toWid', $quantity, ${userId.isNotEmpty ? "'$userId'" : 'NULL'}, ${remoteId.isNotEmpty ? "'$remoteId'" : 'NULL'}, ${createdAt != null ? "'$createdAt'" : 'NULL'});";
      await customStatement(sql);
    } catch (_) {}
  }
}
