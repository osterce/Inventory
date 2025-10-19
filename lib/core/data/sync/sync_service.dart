import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import '../../utils/app_logger.dart';
import '../local/app_database.dart';
import 'package:drift/drift.dart' as d;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class SyncService {
  final AppDatabase db;
  final SupabaseClient client;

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
    final usersTable = _tableName('SUPABASE_USERS_TABLE', 'users');
    if (kDebugMode) developer.log('SyncService.pushPendingUserProfiles: start', name: 'SyncService');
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
      if (kDebugMode) developer.log('SyncService.pushPendingUserProfiles: no pending rows', name: 'SyncService');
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
        if (kDebugMode) developer.log('SyncService.pushPendingUserProfiles: inserting for pending localId=$localId payload=$payload', name: 'SyncService');
        final insertRes = await client.from(usersTable).insert(payload).select();
        AppLogger.d('SyncService.pushPendingUserProfiles: insertRes=$insertRes', name: 'SyncService');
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
          AppLogger.d('SyncService.pushPendingUserProfiles: apply-remote-to-local failed: $e', name: 'SyncService');
        }
      } catch (e) {
        if (kDebugMode) developer.log('SyncService.pushPendingUserProfiles: insert failed: $e', name: 'SyncService');
        // leave pending for retry
      }
    }

    // log remaining pending count
    try {
      await db.customSelect('SELECT count(1) as c FROM users WHERE pending_remote_insert = 1').get();
    } catch (_) {}
  }

  /// Push local DB rows to Supabase (upsert)
  Future<void> syncLocalToRemote() async {
    if (kDebugMode) developer.log('SyncService.syncLocalToRemote: start', name: 'SyncService');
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
        if (kDebugMode) developer.log('SyncService.syncLocalToRemote: upserting users count=${urows.length}', name: 'SyncService');
        final ur = await client.from(usersTable).upsert(urows).select();
        if (kDebugMode) developer.log('SyncService.syncLocalToRemote: users upsert response=$ur', name: 'SyncService');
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
        if (kDebugMode) developer.log('SyncService.syncLocalToRemote: upserting branches count=${brows.length}', name: 'SyncService');
        final br = await client.from(branchesTable).upsert(brows).select();
        if (kDebugMode) developer.log('SyncService.syncLocalToRemote: branches upsert response=$br', name: 'SyncService');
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
        if (kDebugMode) developer.log('SyncService.syncLocalToRemote: upserting roles count=${rrows.length}', name: 'SyncService');
        final rr = await client.from(rolesTable).upsert(rrows).select();
        if (kDebugMode) developer.log('SyncService.syncLocalToRemote: roles upsert response=$rr', name: 'SyncService');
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
        if (kDebugMode) developer.log('SyncService.syncLocalToRemote: upserting user_branches count=${ubrows.length}', name: 'SyncService');
        final ur = await client.from(userBranchesTable).upsert(ubrows).select();
        if (kDebugMode) developer.log('SyncService.syncLocalToRemote: user_branches upsert response=$ur', name: 'SyncService');
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // remote user_branches not found; skip
      } else {
        // ignored
      }
    }
  }

  /// Pull remote rows from Supabase and upsert into local DB
  Future<void> syncRemoteToLocal() async {
  if (kDebugMode) developer.log('SyncService.syncRemoteToLocal: start', name: 'SyncService');
    // Users
    final usersTableRead = _tableName('SUPABASE_USERS_TABLE', 'users');
    try {
      if (kDebugMode) developer.log('SyncService.syncRemoteToLocal: fetching users from $usersTableRead', name: 'SyncService');
      final dynamic res = await client.from(usersTableRead).select();
      if (kDebugMode) developer.log('SyncService.syncRemoteToLocal: users raw response=$res', name: 'SyncService');
      final dynamic data = (res is List) ? res : (res?.data);
      if (data is List) {
        if (kDebugMode) developer.log('SyncService.syncRemoteToLocal: users fetched count=${data.length}', name: 'SyncService');
        for (final item in data) {
            try {
              final id = item['id'] as String?;
              final email = item['email'] as String?;
              final passwordHash = item['password_hash'] as String?;
              final role = item['role'] as String?;
              final nameVal = item['name'] as String?;
              final active = item['active'] as bool? ?? true;
              AppLogger.d('SyncService.syncRemoteToLocal: raw user item=$item', name: 'SyncService');
              AppLogger.d('SyncService.syncRemoteToLocal: mapped values id=$id email=$email name=$nameVal role=$role active=$active', name: 'SyncService');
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
              }
            } catch (e) {
              AppLogger.d('SyncService.syncRemoteToLocal: skipping malformed user item: $e', name: 'SyncService');
            }
        }
      } else {
        if (kDebugMode) developer.log('SyncService.syncRemoteToLocal: users fetch returned non-list or empty', name: 'SyncService');
      }
    } catch (e) {
      if (kDebugMode) developer.log('SyncService.syncRemoteToLocal: users fetch error: $e', name: 'SyncService');
      if (e is PostgrestException && e.code == 'PGRST205') {
        if (kDebugMode) developer.log('SyncService.syncRemoteToLocal: users table not found remotely (PGRST205)', name: 'SyncService');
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
        // ignored
      }
    }
    AppLogger.d('SyncService.syncRemoteToLocal: finished', name: 'SyncService');
  }
}
