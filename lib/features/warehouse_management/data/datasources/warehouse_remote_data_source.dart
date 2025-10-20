import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/warehouse.dart' as domain;
import 'dart:developer' as developer;

abstract class WarehouseRemoteDataSource {
  Future<Map<String, dynamic>?> createWarehouse(domain.Warehouse wh);
  Future<Map<String, dynamic>?> updateWarehouse(domain.Warehouse wh);
  Future<void> deleteWarehouse(String id);
  Future<List<domain.Warehouse>> fetchAllWarehouses();
}

class WarehouseRemoteDataSourceImpl implements WarehouseRemoteDataSource {
  final SupabaseClient client;
  WarehouseRemoteDataSourceImpl(this.client);

  String _tableName() => const String.fromEnvironment('SUPABASE_WAREHOUSES_TABLE', defaultValue: 'warehouses');

  @override
  Future<Map<String, dynamic>?> createWarehouse(domain.Warehouse wh) async {
    final table = _tableName();
    try {
      final nowIso = DateTime.now().toIso8601String();
      final payload = {
        'id': wh.id,
        'name': wh.name,
        'description': wh.description,
        'branch_id': wh.branchId,
        'is_active': wh.isActive,
        'created_at': wh.createdAt?.toIso8601String() ?? nowIso,
        'updated_at': wh.updatedAt?.toIso8601String() ?? nowIso,
      };
      developer.log('warehouse_remote:create - payload: $payload', name: 'warehouse_remote');
      final res = await client.from(table).insert(payload).select();
      developer.log('warehouse_remote:create - supabase response raw: $res', name: 'warehouse_remote');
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
      if (data is Map<String, dynamic>) {
        developer.log('warehouse_remote:create - returning row: $data', name: 'warehouse_remote');
        return Map<String, dynamic>.from(data);
      }
      return null;
    } catch (e) {
      developer.log('warehouse_remote:create - exception: $e', name: 'warehouse_remote', error: e);
      rethrow;
    }
  }

  @override
  Future<void> deleteWarehouse(String id) async {
    await client.from(_tableName()).delete().eq('id', id);
  }

  @override
  Future<List<domain.Warehouse>> fetchAllWarehouses() async {
    final res = await client.from(_tableName()).select();
    final dynamic data = res;
    if (data is! List) return [];
    return data.map<domain.Warehouse>((item) {
      return domain.Warehouse(
        id: item['id'] as String,
        name: (item['name'] as String?) ?? '',
        description: (item['description'] as String?) ?? '',
        branchId: (item['branch_id'] as String?) ?? '',
        isActive: item.containsKey('is_active') ? (item['is_active'] as bool) : true,
        createdAt: item['created_at'] != null ? DateTime.tryParse(item['created_at'] as String) : null,
        updatedAt: item['updated_at'] != null ? DateTime.tryParse(item['updated_at'] as String) : null,
      );
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> updateWarehouse(domain.Warehouse wh) async {
    final table = _tableName();
    try {
      final nowIso = DateTime.now().toIso8601String();
      final res = await client.from(table).update({
        'name': wh.name,
        'description': wh.description,
        'branch_id': wh.branchId,
        'is_active': wh.isActive,
        'updated_at': nowIso,
      }).eq('id', wh.id.toString()).select();
      developer.log('warehouse_remote:update - payload updated_at: $nowIso', name: 'warehouse_remote');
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
