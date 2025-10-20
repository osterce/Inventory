import 'package:supabase_flutter/supabase_flutter.dart';
import '../local/app_database.dart' show Employee;
import 'dart:developer' as developer;

abstract class EmployeesRemoteDataSource {
  Future<Map<String, dynamic>?> createEmployee(Employee e);
  Future<Map<String, dynamic>?> updateEmployee(Employee e);
  Future<void> deleteEmployee(String id);
  Future<List<Employee>> fetchAllEmployees();
}

class EmployeesRemoteDataSourceImpl implements EmployeesRemoteDataSource {
  final SupabaseClient client;
  EmployeesRemoteDataSourceImpl(this.client);

  String _tableName() => const String.fromEnvironment('SUPABASE_EMPLOYEES_TABLE', defaultValue: 'employees');

  @override
  Future<Map<String, dynamic>?> createEmployee(Employee e) async {
    final table = _tableName();
    try {
      final nowIso = DateTime.now().toIso8601String();
      final payload = {
        'id': e.id,
        'name': e.name,
        'email': e.email,
        'role_id': e.roleId,
        'branch_id': e.branchId,
        'is_active': e.isActive,
        'created_at': e.createdAt?.toIso8601String() ?? nowIso,
        'updated_at': e.updatedAt?.toIso8601String() ?? nowIso,
      };
      developer.log('employees_remote:create - payload: $payload', name: 'employees_remote');
      final res = await client.from(table).insert(payload).select();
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
      developer.log('employees_remote:create - exception: $e', name: 'employees_remote', error: e);
      rethrow;
    }
  }

  @override
  Future<void> deleteEmployee(String id) async {
    await client.from(_tableName()).delete().eq('id', id);
  }

  @override
  Future<List<Employee>> fetchAllEmployees() async {
    final res = await client.from(_tableName()).select();
    final dynamic data = res;
    if (data is! List) return [];
    return data.map<Employee>((item) {
      return Employee(
        id: item['id'] as String,
        name: (item['name'] as String?) ?? '',
        email: (item['email'] as String?) ?? '',
        roleId: (item['role_id'] as String?) ?? '',
        branchId: (item['branch_id'] as String?) ?? '',
        isActive: item.containsKey('is_active') ? (item['is_active'] as bool) : true,
        createdAt: item['created_at'] != null ? DateTime.tryParse(item['created_at'] as String) : null,
        updatedAt: item['updated_at'] != null ? DateTime.tryParse(item['updated_at'] as String) : null,
      );
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> updateEmployee(Employee e) async {
    final table = _tableName();
    try {
      final nowIso = DateTime.now().toIso8601String();
      final res = await client.from(table).update({
        'name': e.name,
        'email': e.email,
        'role_id': e.roleId,
        'branch_id': e.branchId,
        'is_active': e.isActive,
        'updated_at': nowIso,
      }).eq('id', e.id).select();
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
      rethrow;
    }
  }
}
