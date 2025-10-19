import 'package:supabase_flutter/supabase_flutter.dart';
import '../local/app_database.dart';
import 'package:drift/drift.dart' as d;
import 'package:flutter_dotenv/flutter_dotenv.dart';
// Logging removed intentionally to keep the debug console clean.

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

  /// Push local DB rows to Supabase (upsert)
  Future<void> syncLocalToRemote() async {
    // syncLocalToRemote started
    // Users
    final usersTable = _tableName('SUPABASE_USERS_TABLE', 'users');
    try {
      final users = await db.getAllUsers();
      final List<Map<String, dynamic>> urows = users.map((u) => {
            'id': u.id,
            'email': u.email,
            'password_hash': u.passwordHash,
            'role': u.role,
            'active': u.active,
          }).toList();
      if (urows.isNotEmpty) {
        await client.from(usersTable).upsert(urows).select();
      } else {
        // no local users to sync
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
      } else {
        // no local branches to sync
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // remote branches table not found; skip branches sync
      } else {
        // branches upsert error: ignored
      }
    }
  }

  /// Pull remote rows from Supabase and upsert into local DB
  Future<void> syncRemoteToLocal() async {
    // syncRemoteToLocal started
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
            final active = item['active'] as bool? ?? true;
            if (id != null && email != null) {
              final user = UsersCompanion(
                id: d.Value(id),
                email: d.Value(email),
                passwordHash: passwordHash != null ? d.Value(passwordHash) : d.Value.absent(),
                role: role != null ? d.Value(role) : d.Value.absent(),
                active: (item.containsKey('active') && item['active'] != null) ? d.Value(active) : d.Value.absent(),
              );
              await db.insertOrUpdateUser(user);
            }
          } catch (e) {
            // ignore malformed user item
          }
        }
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'PGRST205') {
        // users table missing remotely
      } else {
        // users fetch error ignored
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
  }
}
