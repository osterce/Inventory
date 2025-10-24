import 'package:supabase_flutter/supabase_flutter.dart';

import '../local/app_database.dart';
import '../local/daos.dart';
import 'package:drift/drift.dart' as d;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'dart:developer' as developer;
import 'dart:async';

class SyncService {
  final AppDatabase db;
  final SupabaseClient client;

  // Last successful sync timestamp (UTC). Exposed to callers and via stream so
  // UI can display the real last-sync time.
  DateTime? _lastSyncUtc;
  final StreamController<DateTime?> _lastSyncController = StreamController<DateTime?>.broadcast();

  /// Stream of last sync timestamps (UTC). Emits a value whenever last sync is updated.
  Stream<DateTime?> get lastSyncStream => _lastSyncController.stream;

  /// Last sync timestamp in UTC, or null if never synced.
  DateTime? get lastSyncUtc => _lastSyncUtc;

  SyncService(this.db, this.client);

  String _tableName(String envKey, String defaultName) {
    try {
      final val = dotenv.env[envKey];
      if (val != null && val.isNotEmpty) return val;
    } catch (_) {
      // ignore: avoid_print
    }
    return defaultName;
  }

  /// Push user profiles that were created locally but skipped remote insert
  /// because signUp didn't return a session. This should be called after
  /// a successful sign-in (session available).
  Future<void> pushPendingUserProfiles() async {
    try { developer.log('SyncService: pushPendingUserProfiles START', name: 'sync_service'); } catch (_) {}
    final usersTable = _tableName('SUPABASE_USERS_TABLE', 'users');
  // pushPendingUserProfiles: start
    // Defensive: the local DB schema may not include the `pending_remote_insert` column
    // (old DB files, emulator/simulator copies). Handle that case clearly and return
    // early so the app doesn't log an opaque SqliteException.
    List<dynamic> pending = const [];
    try {
      // Query local DB for pending rows
      final rows = await db.customSelect('SELECT id, email, name, role, active FROM users WHERE pending_remote_insert = 1').get();
      pending = rows;
    } catch (e) {
      return;
    }

    if (pending.isEmpty) {
      // no pending rows
      return;
    }

    // read current authenticated user from Supabase client (if any)
    final currentUser = client.auth.currentUser;
    final currentUserId = currentUser?.id;
    final currentUserEmail = currentUser?.email;

    for (final row in pending) {
      final localId = row.data['id'] as String?;
      final email = row.data['email'] as String?;
      if (localId == null || email == null) continue;

      // Only push the pending profile that belongs to the currently signed-in user.
      // The local DB uses numeric/string IDs that are not UUIDs. The remote `users`
      // table expects a UUID primary key (the Supabase auth user id). Trying to insert
      // the local numeric id causes Postgrest 22P02 errors. To avoid this:
      // - If the pending row's email matches the signed-in user's email, set the
      //   payload id to the authenticated user's UUID (currentUserId) so the profile
      //   is created/owned by the correct auth user.
      // - Otherwise, skip inserting other users' pending rows because the signed-in
      //   user is not authorized to create profiles for other accounts (RLS).
      if (currentUserEmail == null || currentUserId == null) {
        // no authenticated user available; cannot push pending profiles
        return;
      }

      if (email != currentUserEmail) {
        // skipping pending profile because it does not belong to the signed-in user
        continue;
      }

      // Try to resolve branch mapping for this local user so we can include it in the
      // remote profile insert (previously branch was missing and remote row had null).
      String? branchForUser;
      try {
        final allUserBranches = await db.getAllUserBranches();
        for (final ub in allUserBranches) {
          if (ub.userId == localId) {
            branchForUser = ub.branchId;
            break;
          }
        }
      } catch (_) {}

      final payload = {
        'id': currentUserId,
        'email': email,
        'name': row.data['name'] as String?,
        'role': row.data['role'] as String?,
        'branch': branchForUser,
        'active': (row.data['active'] == 1 || row.data['active'] == true),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
      try {
        // inserting for pending localId
        final insertRes = await client.from(usersTable).insert(payload).select();
        // if succeeded, insert the remote row into local DB and remove the numeric local row
        try {
          if (insertRes.isNotEmpty) {
            final remote = insertRes[0];
            final remoteId = remote['id'] as String?;
            final remoteEmail = remote['email'] as String?;
            final remoteName = remote['name'] as String?;
            final remoteRole = remote['role'] as String?;
            final remoteBranch = remote['branch'] as String?;
            final remoteActive = (remote['active'] == true || remote['active'] == 1);
            if (remoteId != null && remoteEmail != null) {
              final userComp = UsersCompanion(
                id: d.Value(remoteId),
                email: d.Value(remoteEmail),
                name: remoteName != null ? d.Value(remoteName) : d.Value.absent(),
                role: remoteRole != null ? d.Value(remoteRole) : d.Value.absent(),
                active: d.Value(remoteActive),
              );
              await db.insertOrUpdateUser(userComp);
              // insert user_branch mapping if present
              if (remoteBranch != null) {
                final ub = UserBranchesCompanion(userId: d.Value(remoteId), branchId: d.Value(remoteBranch));
                await db.insertOrUpdateUserBranch(ub);
              }
              // remove original numeric local user and its user_branches mapping to avoid duplicates
              try {
                await db.customStatement('DELETE FROM user_branches WHERE user_id = ?', [localId]);
              } catch (_) {}
              try {
                await db.customStatement('DELETE FROM users WHERE id = ?', [localId]);
              } catch (_) {}
            }
          }
        } catch (e) {
          // apply-remote-to-local failed
        }
      } catch (e) {
        // leave pending for retry
      }
    }

    // log remaining pending count
    try {
      await db.customSelect('SELECT count(1) as c FROM users WHERE pending_remote_insert = 1').get();
    } catch (_) {}
    try { developer.log('SyncService: pushPendingUserProfiles END', name: 'sync_service'); } catch (_) {}
  }

  /// Push local DB rows to Supabase (upsert)
  Future<void> syncLocalToRemote() async {
    try { developer.log('SyncService: syncLocalToRemote START', name: 'sync_service'); } catch (_) {}
  // syncLocalToRemote start
    // Users
    final usersTable = _tableName('SUPABASE_USERS_TABLE', 'users');
    try {
      final users = await db.getAllUsers();
      // Map local numeric/string ids to remote UUID only when the email matches the
      // currently authenticated user. For other rows, avoid writing local numeric ids
      // into the remote UUID column. Instead, upsert using the auth user's id when
      // applicable.
      final current = client.auth.currentUser;
      final currentEmail = current?.email?.trim().toLowerCase();
      final currentId = current?.id;
      final List<Map<String, dynamic>> urows = [];
      for (final u in users) {
        if (currentEmail != null && u.email.trim().toLowerCase() == currentEmail && currentId != null) {
          urows.add({
            'id': currentId,
            'email': u.email.trim().toLowerCase(),
            'password_hash': u.passwordHash,
            'role': u.role,
            'active': u.active,
          });
        } else {
          // Skip syncing other users' profiles directly as the authenticated client
          // cannot create/modify other users due to RLS. These rows will be
          // synchronized when their respective users authenticate.
        }
      }
  if (urows.isNotEmpty) {
  await client.from(usersTable).upsert(urows).select();
  }
    } catch (e) {
      // Handle missing table (Postgrest PGRST205) specially so the app doesn't spam logs with raw exceptions
      if (e is PostgrestException && e.code == 'PGRST205') {
        // remote users table not found; skip users sync
      } else {
        // users upsert error: ignored
      }
    }

    // Branches
    final branchesTable = _tableName('SUPABASE_BRANCHES_TABLE', 'branches');
    try {
      final branches = await db.getAllBranches();
  final List<Map<String, dynamic>> brows = branches.map((b) => {
    'id': b.id,
    'name': b.name,
    'address': b.address,
    'city': b.city,
    'is_active': b.isActive,
    'created_at': b.createdAt?.toIso8601String(),
    'updated_at': b.updatedAt?.toIso8601String(),
      }).toList();
  if (brows.isNotEmpty) {
  await client.from(branchesTable).upsert(brows).select();
  }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // remote branches table not found; skip branches sync
      } else {
        // branches upsert error: ignored
      }
    }
    // Roles
    final rolesTable = _tableName('SUPABASE_ROLES_TABLE', 'roles');
    try {
      final roles = await db.getAllRoles();
      final List<Map<String, dynamic>> rrows = roles.map((r) => {
        'id': r.id,
        'name': r.name,
        'description': r.description,
        'permissions': r.permissions,
        'is_active': r.isActive,
        'created_at': r.createdAt?.toIso8601String(),
        'updated_at': r.updatedAt?.toIso8601String(),
      }).toList();
  if (rrows.isNotEmpty) {
  await client.from(rolesTable).upsert(rrows).select();
  }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // remote roles table not found; skip
      } else {
        // ignored
      }
    }

    // UserBranches (associations)
    final userBranchesTable = _tableName('SUPABASE_USER_BRANCHES_TABLE', 'user_branches');
    try {
      final userBranches = await db.getAllUserBranches();
      final List<Map<String, dynamic>> ubrows = userBranches.map((ub) => {
        'user_id': ub.userId,
        'branch_id': ub.branchId,
      }).toList();
  if (ubrows.isNotEmpty) {
  await client.from(userBranchesTable).upsert(ubrows).select();
  }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // remote user_branches not found; skip
      } else {
        // ignored
      }
    }
    // Products (use typed DAO)
    final productsTable = _tableName('SUPABASE_PRODUCTS_TABLE', 'products');
    try {
      final products = await ProductsDao(db).getAllProducts();
      final List<Map<String, dynamic>> prows = products.map((p) => {
        'id': p.id,
        'name': p.name,
        'description': p.description,
        'price': p.price,
        'sku': p.sku,
        'is_active': p.isActive,
        'created_at': p.createdAt?.toIso8601String(),
        'updated_at': p.updatedAt?.toIso8601String(),
      }).toList();
      if (prows.isNotEmpty) {
        await client.from(productsTable).upsert(prows).select();
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // remote products table not found; skip
      }
    }

    // Inventory
    final inventoryTable = _tableName('SUPABASE_INVENTORY_TABLE', 'inventory');
    try {
      List<Map<String, dynamic>> payload = [];
      try {
        // Preferred path: use typed DAO
        final inv = await InventoryDao(db).getAllInventory();
        if (inv.isNotEmpty) {
          final now = DateTime.now().toUtc();
          final minYear = 1970;
          final maxYear = now.year + 2; // allow small clock skew
          payload = inv.map((p) {
            String? updated;
            try {
              final u = p.updatedAt;
              if (u != null) {
                if (u.year >= minYear && u.year <= maxYear) {
                  updated = u.toIso8601String();
                } else {
                  developer.log('SyncService: dropping implausible updated_at from DAO for inventory id=${p.id} val=${u.toIso8601String()}', name: 'sync_service');
                  updated = null;
                }
              }
            } catch (e) {
              updated = null;
            }
            return {
              'id': p.id,
              'product_id': p.productId,
              'warehouse_id': p.warehouseId,
              'quantity': p.quantity,
              'updated_at': updated,
            };
          }).toList();
        }
      } catch (e) {
        // If DAO mapping fails (FormatException on malformed updated_at),
        // fall back to a raw select and defensively normalize values.
        developer.log('SyncService: InventoryDao.getAllInventory failed, falling back to raw fetch e=$e', name: 'sync_service', error: e);
        try {
          final rows = await db.customSelect('SELECT id, product_id, warehouse_id, quantity, updated_at FROM inventory').get();
          payload = rows.map((r) {
            final data = r.data;
            final id = data['id']?.toString() ?? '';
            final productId = data['product_id']?.toString() ?? '';
            final warehouseId = data['warehouse_id']?.toString() ?? '';
            final qtyRaw = data['quantity'];
            final int qty = qtyRaw is int ? qtyRaw : int.tryParse(qtyRaw?.toString() ?? '') ?? 0;
            // Normalize updated_at values (common formats like 'YYYY-MM-DD HH:MM:SS')
            DateTime? parseUpdatedAt(dynamic rawVal) {
              try {
                if (rawVal == null) return null;
                if (rawVal is DateTime) return rawVal;
                final s = rawVal.toString().trim();
                if (s.isEmpty) return null;
                // If it's a pure integer string, try interpret as epoch seconds or ms
                if (RegExp(r'^\d+ ? ? ? ? ? ?$').hasMatch(s)) {
                  try {
                    final asInt = int.parse(s);
                    if (asInt > 1000000000000) {
                      return DateTime.fromMillisecondsSinceEpoch(asInt, isUtc: true);
                    } else {
                      return DateTime.fromMillisecondsSinceEpoch(asInt * 1000, isUtc: true);
                    }
                  } catch (_) {
                    // fall through
                  }
                }
                String norm = s.replaceFirst(' ', 'T');
                var dt = DateTime.tryParse(norm);
                if (dt != null) return dt;
                final cleaned = norm.replaceAll(RegExp(r"[^0-9T:\-+.Z]"), '');
                return DateTime.tryParse(cleaned);
              } catch (_) {
                return null;
              }
            }

            DateTime? updatedAt = parseUpdatedAt(data['updated_at']);
            // Validate parsed date is reasonable (avoid years far in past/future)
            if (updatedAt != null) {
              final now = DateTime.now().toUtc();
              final minYear = 1970;
              final maxYear = now.year + 2; // allow small clock skew
              if (updatedAt.year < minYear || updatedAt.year > maxYear) {
                developer.log('SyncService: dropping implausible updated_at for inventory id=$id val=${data['updated_at']}', name: 'sync_service');
                updatedAt = null;
              }
            }

            final map = {
              'id': id,
              'product_id': productId,
              'warehouse_id': warehouseId,
              'quantity': qty,
              'updated_at': updatedAt?.toIso8601String(),
            };
            return map;
          }).toList();
        } catch (e2) {
          developer.log('SyncService: inventory raw fetch failed e=$e2', name: 'sync_service', error: e2);
        }
      }

      if (payload.isNotEmpty) {
        try {
          developer.log('SyncService: upserting ${payload.length} inventory rows to $inventoryTable payload_sample=${payload.isNotEmpty?payload[0].toString():null}', name: 'sync_service');
        } catch (_) {}
        try {
          try {
            // Log final payload (careful: can be large)
            developer.log('SyncService: inventory upsert final payload=${payload.toString()}', name: 'sync_service');
          } catch (_) {}
          final resp = await client.from(inventoryTable).upsert(payload).select();
          try { developer.log('SyncService: inventory upsert response count=${(resp as List?)?.isNotEmpty == true ? (resp as List).length : 0}', name: 'sync_service'); } catch (_) {}
        } catch (e) {
          if (e is PostgrestException && e.code == 'PGRST205') {
            developer.log('SyncService: inventory upsert failed PGRST205 table missing: $inventoryTable', name: 'sync_service', error: e);
          } else {
            developer.log('SyncService: inventory upsert failed error=$e', name: 'sync_service', error: e);
          }
        }
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // inventory table missing remotely
      } else {
        developer.log('SyncService: failed preparing inventory payload err=$e', name: 'sync_service', error: e);
      }
    }

    // Employees
    final employeesTable = _tableName('SUPABASE_EMPLOYEES_TABLE', 'employees');
    try {
      final emps = await EmployeesDao(db).getAllEmployees();
      if (emps.isNotEmpty) {
        final List<Map<String, dynamic>> payload = emps.map((e) => {
          'id': e.id,
          'name': e.name,
          'email': e.email,
          'role_id': e.roleId,
          'branch_id': e.branchId,
          'is_active': e.isActive,
          'created_at': e.createdAt?.toIso8601String(),
          'updated_at': e.updatedAt?.toIso8601String(),
        }).toList();
        await client.from(employeesTable).upsert(payload).select();
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // employees table missing remotely
      }
    }

    // Employee <-> Warehouses mappings
    final ewTable = _tableName('SUPABASE_EMPLOYEE_WAREHOUSES_TABLE', 'employee_warehouses');
    try {
      // fetch local mappings
      List<Map<String, dynamic>> mappings = const [] as List<Map<String, dynamic>>;
      try {
        final rows = await EmployeesDao(db).getEmployeeWarehouses();
        mappings = rows.map((r) => {'employee_id': r.employeeId, 'warehouse_id': r.warehouseId}).toList();
      } catch (_) {}
      if (mappings.isNotEmpty) {
        final List<Map<String, dynamic>> payload = mappings.map((m) => {
          'employee_id': m['employee_id'],
          'warehouse_id': m['warehouse_id'],
        }).toList();
        await client.from(ewTable).upsert(payload).select();
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // remote mapping table missing
      }
    }
    try { developer.log('SyncService: syncLocalToRemote END', name: 'sync_service'); } catch (_) {}
    // Update last-sync timestamp (UTC) and notify listeners
    try {
      _lastSyncUtc = DateTime.now().toUtc();
      _lastSyncController.add(_lastSyncUtc);
    } catch (_) {}
  }

  /// Pull remote rows from Supabase and upsert into local DB
  Future<void> syncRemoteToLocal() async {
    try { developer.log('SyncService: syncRemoteToLocal START', name: 'sync_service'); } catch (_) {}
  // syncRemoteToLocal start
    // Users
    final usersTableRead = _tableName('SUPABASE_USERS_TABLE', 'users');
    try {
      final dynamic res = await client.from(usersTableRead).select();
      final dynamic data = (res is List) ? res : (res?.data);
      if (data is List) {
        for (final item in data) {
            try {
              final id = item['id'] as String?;
              final email = item['email'] as String?;
              final passwordHash = item['password_hash'] as String?;
              final role = item['role'] as String?;
              final nameVal = item['name'] as String?;
              final active = item['active'] as bool? ?? true;
              
              if (id != null && email != null) {
                final user = UsersCompanion(
                  id: d.Value(id),
                  email: d.Value(email),
                  passwordHash: passwordHash != null ? d.Value(passwordHash) : d.Value.absent(),
                  name: nameVal != null ? d.Value(nameVal) : d.Value.absent(),
                  role: role != null ? d.Value(role) : d.Value.absent(),
                  active: (item.containsKey('active') && item['active'] != null) ? d.Value(active) : d.Value.absent(),
                );
                await db.insertOrUpdateUser(user);
                // If remote item contains branch, ensure mapping exists locally
                try {
                  final remoteBranch = item['branch'] as String?;
                  if (remoteBranch != null) {
                    final ub = UserBranchesCompanion(userId: d.Value(id), branchId: d.Value(remoteBranch));
                    await db.insertOrUpdateUserBranch(ub);
                  }
                } catch (e) {
                  // No action required for malformed branch mapping
                }
              }
            } catch (e) {
              // No action required for malformed user item
            }
        }
      } else {
        // users fetch returned non-list or empty
      }
    } catch (e) {
      // users fetch error
      if (e is PostgrestException && e.code == 'PGRST205') {
        // users table not found remotely (PGRST205)
      }
    }

    // Branches
    final branchesTableRead = _tableName('SUPABASE_BRANCHES_TABLE', 'branches');
    try {
      final dynamic res = await client.from(branchesTableRead).select();
      final dynamic data = (res is List) ? res : (res?.data);
      if (data is List) {
        for (final item in data) {
          try {
            final id = item['id'] as String?;
            final name = item['name'] as String?;
            final address = item['address'] as String?;
            final city = item['city'] as String?;
            if (id != null && name != null) {
              final branch = BranchesCompanion(
                id: d.Value(id),
                name: d.Value(name),
                address: address != null ? d.Value(address) : d.Value.absent(),
                city: city != null ? d.Value(city) : d.Value.absent(),
                createdAt: item.containsKey('created_at') && item['created_at'] != null ? d.Value(DateTime.tryParse(item['created_at'] as String)) : d.Value.absent(),
                updatedAt: item.containsKey('updated_at') && item['updated_at'] != null ? d.Value(DateTime.tryParse(item['updated_at'] as String)) : d.Value.absent(),
              );
              await db.insertBranch(branch);
            }
          } catch (e) {
            // ignore malformed branch item
          }
        }
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // branches table missing remotely
      } else {
        // branches fetch error ignored
      }
    }

    // Roles
    final rolesTableRead = _tableName('SUPABASE_ROLES_TABLE', 'roles');
    try {
      final dynamic rres = await client.from(rolesTableRead).select();
      final dynamic rdata = (rres is List) ? rres : (rres?.data);
      if (rdata is List) {
        for (final item in rdata) {
          try {
            final id = item['id'] as String?;
            final name = item['name'] as String?;
            final description = item['description'] as String?;
            final permissions = item['permissions'] as String?;
            final isActive = item['is_active'] is bool ? item['is_active'] as bool : (item['is_active'] == 1);
            if (id != null && name != null) {
              final role = RolesCompanion(
                id: d.Value(id),
                name: d.Value(name),
                description: description != null ? d.Value(description) : d.Value.absent(),
                permissions: permissions != null ? d.Value(permissions) : d.Value.absent(),
                isActive: d.Value(isActive),
                createdAt: item.containsKey('created_at') && item['created_at'] != null ? d.Value(DateTime.tryParse(item['created_at'] as String)) : d.Value.absent(),
                updatedAt: item.containsKey('updated_at') && item['updated_at'] != null ? d.Value(DateTime.tryParse(item['updated_at'] as String)) : d.Value.absent(),
              );
              await db.insertOrUpdateRole(role);
            }
          } catch (e) {
            // ignore malformed role item
          }
        }
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // roles table missing remotely
      } else {
        // roles fetch error ignored
      }
    }

  // UserBranches
    final userBranchesTableRead = _tableName('SUPABASE_USER_BRANCHES_TABLE', 'user_branches');
    try {
      final dynamic ubres = await client.from(userBranchesTableRead).select();
      final dynamic ubdata = (ubres is List) ? ubres : (ubres?.data);
      if (ubdata is List) {
        for (final item in ubdata) {
          try {
            final userId = item['user_id'] as String? ?? item['userId'] as String?;
            final branchId = item['branch_id'] as String? ?? item['branchId'] as String?;
            if (userId != null && branchId != null) {
              final ub = UserBranchesCompanion(
                userId: d.Value(userId),
                branchId: d.Value(branchId),
              );
              // Use insertOrUpdateUserBranch to upsert and avoid PK conflicts
              await db.insertOrUpdateUserBranch(ub);
            }
          } catch (e) {
            // ignore malformed ub item
          }
        }
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // user_branches missing remotely
      } else {
        // ignoredº
      }
    }
    // Warehouses (remote -> local)
    final warehousesTableRead = _tableName('SUPABASE_WAREHOUSES_TABLE', 'warehouses');
    try {
      try { developer.log('SyncService: fetching remote warehouses from $warehousesTableRead', name: 'sync_service'); } catch (_) {}
      final dynamic wres = await client.from(warehousesTableRead).select();
      final dynamic wdata = (wres is List) ? wres : (wres?.data);
      if (wdata is List) {
        try { developer.log('SyncService: fetched ${wdata.length} warehouses', name: 'sync_service'); } catch (_) {}
        for (final item in wdata) {
          try {
            final id = item['id'] as String?;
            final name = item['name'] as String?;
            if (id == null || name == null) continue;
            try {
              await db.insertOrUpdateWarehouseRaw({
                'id': id,
                'name': name,
                'description': item['description'],
                'branch_id': item['branch_id'],
                'is_active': item['is_active'],
                'created_at': item['created_at'],
                'updated_at': item['updated_at'],
              });
            } catch (_) {
              try {
                await db.customStatement('INSERT OR REPLACE INTO warehouses (id, name, description, branch_id, is_active) VALUES (?, ?, ?, ?, ?)', [id, name, item['description'], item['branch_id'], item['is_active'] == true || item['is_active'] == 1]);
              } catch (_) {}
            }
          } catch (_) {}
        }
      } else {
        try { developer.log('SyncService: remote warehouses fetch returned empty/non-list', name: 'sync_service'); } catch (_) {}
      }
    } catch (e) {
      try { developer.log('SyncService: error fetching remote warehouses err=${e.toString()}', name: 'sync_service'); } catch (_) {}
    }

    // WarehouseBranches (remote -> local)
    final warehouseBranchesTableRead = _tableName('SUPABASE_WAREHOUSE_BRANCHES_TABLE', 'warehouse_branches');
    try {
      try { developer.log('SyncService: fetching remote warehouse_branches from $warehouseBranchesTableRead', name: 'sync_service'); } catch (_) {}
      final dynamic wbres = await client.from(warehouseBranchesTableRead).select();
      final dynamic wbdata = (wbres is List) ? wbres : (wbres?.data);
      if (wbdata is List) {
        try { developer.log('SyncService: fetched ${wbdata.length} warehouse_branches', name: 'sync_service'); } catch (_) {}
        for (final item in wbdata) {
          try {
            final wid = item['warehouse_id'] as String? ?? item['warehouseId'] as String?;
            final bid = item['branch_id'] as String? ?? item['branchId'] as String?;
            if (wid == null || bid == null) continue;
            try {
              await db.insertOrUpdateWarehouseBranchRaw(wid, bid);
            } catch (_) {
              try {
                await db.customStatement('INSERT OR REPLACE INTO warehouse_branches (warehouse_id, branch_id) VALUES (?, ?)', [wid, bid]);
              } catch (_) {}
            }
          } catch (_) {}
        }
      } else {
        try { developer.log('SyncService: remote warehouse_branches fetch returned empty/non-list', name: 'sync_service'); } catch (_) {}
      }
    } catch (e) {
      try { developer.log('SyncService: error fetching remote warehouse_branches err=${e.toString()}', name: 'sync_service'); } catch (_) {}
    }
    // Products (remote -> local)
    final productsTableRead = _tableName('SUPABASE_PRODUCTS_TABLE', 'products');
    try {
      try { developer.log('SyncService: fetching remote products from $productsTableRead', name: 'sync_service'); } catch (_) {}
      final dynamic pres = await client.from(productsTableRead).select();
      final dynamic pdata = (pres is List) ? pres : (pres?.data);
      if (pdata is List) {
        try { developer.log('SyncService: fetched ${pdata.length} products', name: 'sync_service'); } catch (_) {}
        for (final item in pdata) {
          try {
            final id = item['id'] as String?;
            final name = item['name'] as String?;
            if (id == null || name == null) continue;
            // Upsert product into local DB using DAO if available
            try {
              final productComp = ProductsCompanion(
                id: d.Value(id),
                name: d.Value(name),
                description: item['description'] != null ? d.Value(item['description'] as String) : d.Value.absent(),
                price: item.containsKey('price') && item['price'] != null ? d.Value((item['price'] as num).toDouble()) : d.Value.absent(),
                sku: item['sku'] != null ? d.Value(item['sku'] as String) : d.Value.absent(),
                isActive: item.containsKey('is_active') ? d.Value(item['is_active'] == true || item['is_active'] == 1) : d.Value.absent(),
                createdAt: item.containsKey('created_at') && item['created_at'] != null ? d.Value(DateTime.tryParse(item['created_at'] as String)) : d.Value.absent(),
                updatedAt: item.containsKey('updated_at') && item['updated_at'] != null ? d.Value(DateTime.tryParse(item['updated_at'] as String)) : d.Value.absent(),
              );
              await ProductsDao(db).insertOrUpdateProduct(productComp);
            } catch (_) {
              // fallback: attempt generic insert via customStatement if DAO absent
              try {
                await db.customStatement('INSERT OR REPLACE INTO products (id, name) VALUES (?, ?)', [id, name]);
              } catch (_) {}
            }
          } catch (_) {}
        }
      } else {
        try { developer.log('SyncService: remote products fetch returned empty/non-list', name: 'sync_service'); } catch (_) {}
      }
    } catch (e) {
      try { developer.log('SyncService: error fetching remote products err=${e.toString()}', name: 'sync_service'); } catch (_) {}
    }

    // Inventory (remote -> local)
    final inventoryTableRead = _tableName('SUPABASE_INVENTORY_TABLE', 'inventory');
    try {
      try { developer.log('SyncService: fetching remote inventory from $inventoryTableRead', name: 'sync_service'); } catch (_) {}
      final dynamic ires = await client.from(inventoryTableRead).select();
      final dynamic idata = (ires is List) ? ires : (ires?.data);
      if (idata is List) {
        try { developer.log('SyncService: fetched ${idata.length} inventory rows', name: 'sync_service'); } catch (_) {}
        for (final item in idata) {
          try {
            final id = item['id'] as String?;
            final productId = item['product_id'] as String? ?? item['productId'] as String?;
            final warehouseId = item['warehouse_id'] as String? ?? item['warehouseId'] as String?;
            final quantity = item['quantity'] as num? ?? 0;
            if (id == null || productId == null || warehouseId == null) continue;
            try {
              final int qtyInt = (quantity).toInt();
              final invComp = InventoryCompanion(
                id: d.Value(id),
                productId: d.Value(productId),
                warehouseId: d.Value(warehouseId),
                quantity: d.Value(qtyInt),
                updatedAt: item.containsKey('updated_at') && item['updated_at'] != null ? d.Value(DateTime.tryParse(item['updated_at'] as String)) : d.Value.absent(),
              );
              await InventoryDao(db).insertOrUpdateInventory(invComp);
            } catch (_) {
              try {
                final qtyFallback = int.tryParse(quantity.toString()) ?? 0;
                await db.customStatement('INSERT OR REPLACE INTO inventory (id, product_id, warehouse_id, quantity) VALUES (?, ?, ?, ?)', [id, productId, warehouseId, qtyFallback]);
              } catch (_) {}
            }
          } catch (_) {}
        }
      } else {
        try { developer.log('SyncService: remote inventory fetch returned empty/non-list', name: 'sync_service'); } catch (_) {}
      }
    } catch (e) {
      try { developer.log('SyncService: error fetching remote inventory err=${e.toString()}', name: 'sync_service'); } catch (_) {}
    }
      // Sales (remote -> local)
      try {
        try { developer.log('SyncService: fetching remote sales', name: 'sync_service'); } catch (_) {}
        final dynamic sres = await client.from('sales').select('*, sale_items(*)');
        final dynamic sdata = (sres is List) ? sres : (sres?.data);
        if (sdata is List) {
          try { developer.log('SyncService: fetched ${sdata.length} sales', name: 'sync_service'); } catch (_) {}
          for (final item in sdata) {
            try {
              final id = item['id']?.toString();
              final userId = item['user_id']?.toString();
              final branchId = item['branch_id']?.toString();
              final warehouseId = item['warehouse_id']?.toString();
              final total = item.containsKey('total') && item['total'] != null ? (item['total'] as num).toDouble() : 0.0;
              final status = item['status']?.toString();
              final createdAt = item.containsKey('created_at') && item['created_at'] != null ? item['created_at']?.toString() : null;
              final updatedAt = item.containsKey('updated_at') && item['updated_at'] != null ? item['updated_at']?.toString() : null;
              final paymentMethod = item['payment_method']?.toString();
              if (id != null) {
                try {
                  await db.customStatement('INSERT OR REPLACE INTO sales (id, user_id, branch_id, warehouse_id, total, status, created_at, updated_at, payment_method) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', [id, userId, branchId, warehouseId, total, status, createdAt, updatedAt, paymentMethod]);
                } catch (_) {
                  // fallback: try simple insert
                  try {
                    await db.customStatement("INSERT OR REPLACE INTO sales (id, user_id, branch_id, warehouse_id, total, status) VALUES ('$id', '${userId ?? ''}', '${branchId ?? ''}', '${warehouseId ?? ''}', ${total.toString()}, '${status ?? ''}')");
                  } catch (_) {}
                }

                // Upsert sale_items if present
                try {
                  final items = item['sale_items'] as List<dynamic>? ?? item['items'] as List<dynamic>?;
                  if (items != null) {
                    for (final si in items) {
                      try {
                        final sid = si['id']?.toString() ?? '${id}_${si['product_id']?.toString() ?? 'item'}';
                        final productId = si['product_id']?.toString();
                        final qty = si.containsKey('quantity') && si['quantity'] != null ? (si['quantity'] as num).toInt() : 0;
                        final price = si.containsKey('price') && si['price'] != null ? (si['price'] as num).toDouble() : 0.0;
                        await db.customStatement('INSERT OR REPLACE INTO sale_items (sale_id, product_id, quantity, price, id) VALUES (?, ?, ?, ?, ?)', [id, productId, qty, price, sid]);
                      } catch (_) {}
                    }
                  }
                } catch (_) {}
              }
            } catch (_) {}
          }
        }
      } catch (e) {
        try { developer.log('SyncService: error fetching/applying sales err=${e.toString()}', name: 'sync_service', error: e); } catch (_) {}
      }
      try { developer.log('SyncService: syncRemoteToLocal END', name: 'sync_service'); } catch (_) {}
      // Update last-sync timestamp (UTC) and notify listeners
      try {
        _lastSyncUtc = DateTime.now().toUtc();
        _lastSyncController.add(_lastSyncUtc);
      } catch (_) {}
    // syncRemoteToLocal finished
  }
}
