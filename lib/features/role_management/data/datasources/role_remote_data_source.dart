import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/role.dart' as domain;

abstract class RoleRemoteDataSource {
  Future<void> createRole(domain.Role role);
  Future<List<domain.Role>> getRoles();
  Future<void> updateRole(domain.Role role);
  Future<void> deleteRole(String id);
}

class RoleRemoteDataSourceImpl implements RoleRemoteDataSource {
  final SupabaseClient client;
  final String tableName;
  RoleRemoteDataSourceImpl(this.client, {this.tableName = 'roles'});

  @override
  Future<void> createRole(domain.Role role) async {
    await client.from(tableName).insert({
      'id': role.id,
      'name': role.name,
      'description': role.description,
      'permissions': role.permissions,
      'created_at': role.createdAt?.toIso8601String(),
      'updated_at': role.updatedAt?.toIso8601String(),
    });
  }

  @override
  Future<void> deleteRole(String id) async {
    await client.from(tableName).delete().eq('id', id);
  }

  @override
  Future<List<domain.Role>> getRoles() async {
  final rows = await (client.from(tableName).select() as dynamic).execute();
  if (rows.error != null) return [];
  final data = (rows.data as List).cast<Map<String, dynamic>>();
    return data.map((d) => domain.Role(
      id: d['id'] as String,
      name: d['name'] as String,
      description: d['description'] as String?,
      permissions: d['permissions'] as String?,
      createdAt: d['created_at'] != null ? DateTime.tryParse(d['created_at']) : null,
      updatedAt: d['updated_at'] != null ? DateTime.tryParse(d['updated_at']) : null,
    )).toList();
  }

  @override
  Future<void> updateRole(domain.Role role) async {
    await client.from(tableName).update({
      'name': role.name,
      'description': role.description,
      'permissions': role.permissions,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', role.id);
  }
}
