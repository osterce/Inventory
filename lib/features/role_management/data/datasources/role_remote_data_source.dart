// Clean single implementation of RoleRemoteDataSource
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/role.dart' as domain;
// logging removed

/// Remote datasource for Roles using Supabase/PostgREST.
/// This is a single, clean implementation. It normalizes responses from
/// different Supabase client shapes and logs important events for debugging.
abstract class RoleRemoteDataSource {
  Future<void> createRole(domain.Role role);
  Future<List<domain.Role>> getRoles();
  Future<domain.Role?> getRoleById(String id);
  Future<void> updateRole(domain.Role role);
  Future<void> deleteRole(String id);
}

class RoleRemoteDataSourceImpl implements RoleRemoteDataSource {
  final SupabaseClient client;
  final String tableName;

  RoleRemoteDataSourceImpl(this.client, {this.tableName = 'roles'});

  List<Map<String, dynamic>> _coerceToList(dynamic resp) {
    try {
      if (resp == null) return [];
      if (resp is List) return List<Map<String, dynamic>>.from(resp);
      if (resp is Map && resp['data'] != null) return List<Map<String, dynamic>>.from(resp['data']);
      return [];
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> createRole(domain.Role role) async {
    // createRole invoked
    try {
      final resp = await client.from(tableName).insert({
        'id': role.id,
        'name': role.name,
        'description': role.description,
        'permissions': role.permissions,
        'is_active': role.isActive,
        'created_at': role.createdAt?.toIso8601String(),
        'updated_at': role.updatedAt?.toIso8601String(),
      }).select();

      _coerceToList(resp);
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<void> deleteRole(String id) async {
    // deleteRole invoked
    try {
      await client.from(tableName).delete().eq('id', id).select();
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<List<domain.Role>> getRoles() async {
    try {
      final resp = await client.from(tableName).select();
      // getRoles response processed
      final data = _coerceToList(resp);
      return data.map((d) => domain.Role(
        id: d['id'] as String,
        name: d['name'] as String,
        description: d['description'] as String?,
        permissions: d['permissions'] as String?,
        isActive: d['is_active'] == null ? true : (d['is_active'] is bool ? d['is_active'] as bool : d['is_active'].toString().toLowerCase() == 'true'),
        createdAt: d['created_at'] != null ? DateTime.tryParse(d['created_at']) : null,
        updatedAt: d['updated_at'] != null ? DateTime.tryParse(d['updated_at']) : null,
      )).toList();
    } catch (e) {
      return [];
    }
  }

  @override
  Future<domain.Role?> getRoleById(String id) async {
    try {
      final resp = await client.from(tableName).select().eq('id', id);
      // getRoleById response processed
      final data = _coerceToList(resp);
      if (data.isEmpty) return null;
      final d = data.first;
      return domain.Role(
        id: d['id'] as String,
        name: d['name'] as String,
        description: d['description'] as String?,
        permissions: d['permissions'] as String?,
        isActive: d['is_active'] == null ? true : (d['is_active'] is bool ? d['is_active'] as bool : d['is_active'].toString().toLowerCase() == 'true'),
        createdAt: d['created_at'] != null ? DateTime.tryParse(d['created_at']) : null,
        updatedAt: d['updated_at'] != null ? DateTime.tryParse(d['updated_at']) : null,
      );
    } catch (e) {
      return null;
    }
  }

  @override
  Future<void> updateRole(domain.Role role) async {
    // updateRole invoked
    try {
  await client.from(tableName).update({
        'name': role.name,
        'description': role.description,
        'permissions': role.permissions,
        'is_active': role.isActive,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', role.id).select();
      // updateRole response processed
    } catch (e) {
      rethrow;
    }
  }
}
