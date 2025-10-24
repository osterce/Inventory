import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/warehouse.dart' as domain;
// developer logs removed

abstract class WarehouseRemoteDataSource {
  Future<Map<String, dynamic>?> createWarehouse(domain.Warehouse wh, {List<String>? branchIds});
  Future<Map<String, dynamic>?> updateWarehouse(domain.Warehouse wh, {List<String>? branchIds});
  Future<void> deleteWarehouse(String id);
  Future<List<domain.Warehouse>> fetchAllWarehouses();
}

class WarehouseRemoteDataSourceImpl implements WarehouseRemoteDataSource {
  final SupabaseClient client;
  WarehouseRemoteDataSourceImpl(this.client);

  String _tableName() => const String.fromEnvironment('SUPABASE_WAREHOUSES_TABLE', defaultValue: 'warehouses');

  @override
  Future<Map<String, dynamic>?> createWarehouse(domain.Warehouse wh, {List<String>? branchIds}) async {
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
        if (data is Map<String, dynamic>) {
        // If branchIds were provided, insert mappings into the server-side
        // join table so the many-to-many relation exists on Supabase as well.
        if (branchIds != null && branchIds.isNotEmpty) {
          try {
            final mappingRows = branchIds.map((bid) => {'warehouse_id': data['id'], 'branch_id': bid}).toList();
            // Insert mappings. If duplicates exist, Postgres will error; ignore errors here.
            await client.from('warehouse_branches').insert(mappingRows).select();
          } catch (e) {
            // ignore mapping insert failure
          }
        }
        return Map<String, dynamic>.from(data);
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<void> deleteWarehouse(String id) async {
    // Delete the warehouse row
    await client.from(_tableName()).delete().eq('id', id);
    // Also delete any many-to-many mappings on the server side
    try {
      await client.from('warehouse_branches').delete().eq('warehouse_id', id);
    } catch (_) {}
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
  Future<Map<String, dynamic>?> updateWarehouse(domain.Warehouse wh, {List<String>? branchIds}) async {
    final table = _tableName();
    try {
      final nowIso = DateTime.now().toIso8601String();
      final payload = {
        'name': wh.name,
        'description': wh.description,
        'branch_id': wh.branchId,
        'is_active': wh.isActive,
        'updated_at': nowIso,
      };
  final res = await client.from(table).update(payload).eq('id', wh.id.toString()).select();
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
        // If branchIds were provided, replace mappings on the server side.
        if (branchIds != null) {
          try {
            // Delete existing mappings for this warehouse
            await client.from('warehouse_branches').delete().eq('warehouse_id', wh.id.toString());
            if (branchIds.isNotEmpty) {
              final mappingRows = branchIds.map((bid) => {'warehouse_id': wh.id.toString(), 'branch_id': bid}).toList();
              await client.from('warehouse_branches').insert(mappingRows).select();
            }
          } catch (e) {
            // ignore mapping update failure
          }
        }
        return Map<String, dynamic>.from(data);
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }
}
