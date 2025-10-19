import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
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
    if (kDebugMode) {
      developer.log('BranchRemoteDataSource.createBranch: payload={id: ${branch.id}, name: ${branch.name}, address: ${branch.address}, city: ${branch.city}, is_active: ${branch.isActive}}', name: 'BranchRemoteDataSource');
    }
    // Log current authenticated user to detect RLS/permission issues
    try {
      final cur = client.auth.currentUser;
      if (kDebugMode) developer.log('BranchRemoteDataSource.createBranch: currentUser id=${cur?.id} email=${cur?.email}', name: 'BranchRemoteDataSource');
    } catch (_) {}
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
      if (kDebugMode) developer.log('BranchRemoteDataSource.createBranch: response=$res', name: 'BranchRemoteDataSource');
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
        if (kDebugMode) developer.log('BranchRemoteDataSource.updateBranch: follow-up select for id=${branch.id} returned=$check', name: 'BranchRemoteDataSource');
        try {
          if ((check as dynamic).length != null && (check as dynamic).length > 0) {
            final row = (check as dynamic)[0];
            if (row is Map<String, dynamic>) return Map<String, dynamic>.from(row);
            return row != null ? Map<String, dynamic>.from(Map<String, dynamic>.from(row)) : null;
          }
        } catch (_) {}
      } catch (e) {
        if (kDebugMode) developer.log('BranchRemoteDataSource.updateBranch: follow-up select failed: $e', name: 'BranchRemoteDataSource');
      }
      return null;
    } catch (e, st) {
      if (kDebugMode) {
        developer.log('BranchRemoteDataSource.createBranch: attempted table=$table', name: 'BranchRemoteDataSource');
        developer.log('BranchRemoteDataSource.createBranch: exception=$e', name: 'BranchRemoteDataSource');
        developer.log('BranchRemoteDataSource.createBranch: stack=$st', name: 'BranchRemoteDataSource');
        if (e is PostgrestException) {
          developer.log('BranchRemoteDataSource.createBranch: postgrest.code=${e.code} message=${e.message} details=${e.details} hint=${e.hint}', name: 'BranchRemoteDataSource');
        }
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteBranch(String id) async {
    await client.from(_tableName()).delete().eq('id', id);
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
    if (kDebugMode) {
      developer.log('BranchRemoteDataSource.updateBranch: payload={id: ${branch.id}, name: ${branch.name}, address: ${branch.address}, city: ${branch.city}, is_active: ${branch.isActive}}', name: 'BranchRemoteDataSource');
    }
    try {
      final cur = client.auth.currentUser;
      if (kDebugMode) developer.log('BranchRemoteDataSource.updateBranch: currentUser id=${cur?.id} email=${cur?.email}', name: 'BranchRemoteDataSource');
    } catch (_) {}
    try {
      final res = await client.from(table).update({
        'name': branch.name,
        'address': branch.address,
        'city': branch.city,
        'is_active': branch.isActive,
        'updated_at': branch.updatedAt?.toIso8601String(),
      }).eq('id', branch.id.toString()).select('id,name,address,city,is_active,created_at,updated_at');
      if (kDebugMode) developer.log('BranchRemoteDataSource.updateBranch: response=$res', name: 'BranchRemoteDataSource');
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
    } catch (e, st) {
      if (kDebugMode) {
        developer.log('BranchRemoteDataSource.updateBranch: attempted table=$table', name: 'BranchRemoteDataSource');
        developer.log('BranchRemoteDataSource.updateBranch: exception=$e', name: 'BranchRemoteDataSource');
        developer.log('BranchRemoteDataSource.updateBranch: stack=$st', name: 'BranchRemoteDataSource');
        if (e is PostgrestException) {
          developer.log('BranchRemoteDataSource.updateBranch: postgrest.code=${e.code} message=${e.message} details=${e.details} hint=${e.hint}', name: 'BranchRemoteDataSource');
        }
      }
      rethrow;
    }
  }
}
