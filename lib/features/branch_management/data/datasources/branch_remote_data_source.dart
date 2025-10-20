import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:developer' as developer;
import '../../domain/entities/branch.dart' as domain;

abstract class BranchRemoteDataSource {
  /// Returns the inserted remote row as a map, or null if none.
  Future<Map<String, dynamic>?> createBranch(domain.Branch branch);
  Future<Map<String, dynamic>?> updateBranch(domain.Branch branch);
  Future<void> deleteBranch(String id);
  Future<List<domain.Branch>> fetchAllBranches();
}

class BranchRemoteDataSourceImpl implements BranchRemoteDataSource {
  final SupabaseClient client;
  BranchRemoteDataSourceImpl(this.client);

  String _tableName() => const String.fromEnvironment('SUPABASE_BRANCHES_TABLE', defaultValue: 'branches');

  @override
  Future<Map<String, dynamic>?> createBranch(domain.Branch branch) async {
    // createBranch payload removed
    // Log current authenticated user to detect RLS/permission issues
    // current user info removed
    final table = _tableName();
    try {
      final res = await client.from(table).insert({
        'id': branch.id,
        'name': branch.name,
        'address': branch.address,
        'city': branch.city,
        'is_active': branch.isActive,
        'created_at': branch.createdAt?.toIso8601String(),
        'updated_at': branch.updatedAt?.toIso8601String(),
      }).select();
  // response handling
      // res is usually a List with a single inserted row
      dynamic data;
      try {
        // Postgrest usually returns a list-like object; attempt to read first element
        if ((res as dynamic).length != null && (res as dynamic).length > 0) {
          data = (res as dynamic)[0];
        } else {
          data = null;
        }
      } catch (_) {
        data = null;
      }
  if (data is Map<String, dynamic>) return Map<String, dynamic>.from(data);
      // If update returned no rows, try to fetch the row directly and return it
      try {
        final check = await client.from(table).select('id,name,address,city,is_active,created_at,updated_at').eq('id', branch.id.toString());
        try {
          if ((check as dynamic).length != null && (check as dynamic).length > 0) {
            final row = (check as dynamic)[0];
            if (row is Map<String, dynamic>) return Map<String, dynamic>.from(row);
            return row != null ? Map<String, dynamic>.from(Map<String, dynamic>.from(row)) : null;
          }
        } catch (_) {}
      } catch (e) {
        // follow-up select failed
      }
      return null;
    } catch (e) {
      // exception in createBranch removed
      rethrow;
    }
  }

  @override
  Future<void> deleteBranch(String id) async {
    final table = _tableName();
    try {
      developer.log('branch_remote:delete - attempting to delete branch id=$id', name: 'branch_remote');
      // Pre-check: does the row exist when queried with the same client?
      try {
        final check = await client.from(table).select().eq('id', id);
        developer.log('branch_remote:delete - pre-delete select result: $check', name: 'branch_remote');
      } catch (e) {
        developer.log('branch_remote:delete - pre-delete select failed: $e', name: 'branch_remote', error: e);
      }
      // First remove any many-to-many mappings referencing this branch on the server
      try {
        final res2 = await client.from('warehouse_branches').delete().eq('branch_id', id).select();
        developer.log('branch_remote:delete - warehouse_branches delete response: $res2', name: 'branch_remote');
      } catch (e) {
        developer.log('branch_remote:delete - failed to delete warehouse_branches for branch_id=$id : $e', name: 'branch_remote', error: e);
      }
      // Now delete the branch row itself
      final res = await client.from(table).delete().eq('id', id).select();
      developer.log('branch_remote:delete - supabase response: $res', name: 'branch_remote');
      // If supabase returned no deleted rows, surface a warning
      try {
        if ((res as List).isEmpty) {
          developer.log('branch_remote:delete - warning: delete returned no rows for id=$id', name: 'branch_remote');
        }
      } catch (_) {}
    } catch (e) {
      developer.log('branch_remote:delete - exception when deleting id=$id : $e', name: 'branch_remote', error: e);
      rethrow;
    }
  }

  @override
  Future<List<domain.Branch>> fetchAllBranches() async {
    final res = await client.from(_tableName()).select();
    final dynamic data = res;
    if (data is! List) return [];
    return data.map<domain.Branch>((item) {
      return domain.Branch(
        id: item['id'] as String,
        name: (item['name'] as String?) ?? '',
        address: (item['address'] as String?) ?? '',
        city: (item['city'] as String?) ?? '',
        isActive: item.containsKey('is_active') ? (item['is_active'] as bool) : true,
        createdAt: item['created_at'] != null ? DateTime.tryParse(item['created_at'] as String) : null,
        updatedAt: item['updated_at'] != null ? DateTime.tryParse(item['updated_at'] as String) : null,
      );
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> updateBranch(domain.Branch branch) async {
    final table = _tableName();
    // updateBranch payload removed
    // current user info removed
    try {
      final res = await client.from(table).update({
        'name': branch.name,
        'address': branch.address,
        'city': branch.city,
        'is_active': branch.isActive,
        'updated_at': branch.updatedAt?.toIso8601String(),
      }).eq('id', branch.id.toString()).select('id,name,address,city,is_active,created_at,updated_at');
  // response handling
      dynamic data;
      try {
        if ((res as dynamic).length != null && (res as dynamic).length > 0) {
          data = (res as dynamic)[0];
        } else {
          data = null;
        }
      } catch (_) {
        data = null;
      }
      if (data is Map<String, dynamic>) return Map<String, dynamic>.from(data);
      return null;
    } catch (e) {
      // exception in updateBranch removed
      rethrow;
    }
  }
}
