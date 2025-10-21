import 'package:supabase_flutter/supabase_flutter.dart';
import 'inventory_remote_data_source.dart';
import '../local/app_database.dart' show InventoryData;

import 'dart:developer' as developer;

class InventoryRemoteDataSourceImpl implements InventoryRemoteDataSource {
  final SupabaseClient _client;
  InventoryRemoteDataSourceImpl(this._client);

  @override
  Future<void> init() async {
    // Placeholder: could check connection or ensure required tables exist.
    final _ = _client.hashCode;
    return Future.value();
  }

  String _tableName() => const String.fromEnvironment('SUPABASE_INVENTORY_TABLE', defaultValue: 'inventory');

  @override
  Future<Map<String, dynamic>?> createInventory(InventoryData i) async {
    final table = _tableName();
    try {
      // Verify referenced product and warehouse exist to avoid FK violations
      // verify existence of refs is handled at repository level; perform insert
      final payload = {
        'id': i.id,
        'product_id': i.productId,
        'warehouse_id': i.warehouseId,
        'quantity': i.quantity,
        'updated_at': i.updatedAt?.toIso8601String(),
      };
      final res = await _client.from(table).insert(payload).select();
      final list = (res as List<dynamic>?) ?? [];
      if (list.isNotEmpty) return Map<String, dynamic>.from(list[0]);
      return null;
    } catch (e) {
      developer.log('inventory_remote:create - exception: $e', name: 'inventory_remote', error: e);
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>?> updateInventory(InventoryData i) async {
    final table = _tableName();
    try {
      final res = await _client.from(table).update({
        'product_id': i.productId,
        'warehouse_id': i.warehouseId,
        'quantity': i.quantity,
        'updated_at': i.updatedAt?.toIso8601String(),
      }).eq('id', i.id).select();
      final list = (res as List<dynamic>?) ?? [];
      if (list.isNotEmpty) return Map<String, dynamic>.from(list[0]);
      return null;
    } catch (e) {
      developer.log('inventory_remote:update - exception: $e', name: 'inventory_remote', error: e);
      rethrow;
    }
  }

  @override
  Future<void> deleteInventory(String id) async {
    final table = _tableName();
    try {
      // Pre-delete select to help debugging missing rows or RLS issues
  await _client.from(table).delete().eq('id', id).select();
    } catch (e) {
      developer.log('inventory_remote:delete - exception: $e', name: 'inventory_remote', error: e);
      rethrow;
    }
  }

  @override
  Future<List<InventoryData>> fetchAllInventory() async {
    final table = _tableName();
    final res = await _client.from(table).select();
    final list = (res as List<dynamic>?) ?? [];
    return list.map<InventoryData>((item) => InventoryData(
      id: item['id'] as String,
      productId: item['product_id'] as String,
      warehouseId: item['warehouse_id'] as String,
      quantity: item['quantity'] as int,
      updatedAt: item['updated_at'] != null ? DateTime.tryParse(item['updated_at'] as String) : null,
    )).toList();
  }
}
