import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:developer' as developer;
import '../../domain/entities/sale.dart';

/// Remote datasource for sales using Supabase/PostgREST
class SalesRemoteDataSource {
  final SupabaseClient client;
  SalesRemoteDataSource(this.client);

  Future<List<Sale>> fetchAllSales() async {
    final res = await client.from('sales').select('*, sale_items(*)');
    final data = res as List<dynamic>? ?? [];
    return data.map((d) {
      final m = Map<String, dynamic>.from(d as Map);
      final itemsRaw = m['sale_items'] as List<dynamic>?;
      if (itemsRaw != null) {
        m['items'] = itemsRaw.map((it) => Map<String, dynamic>.from(it as Map)).toList();
      }
      return Sale.fromMap(m);
    }).toList();
  }

  Future<void> insertOrUpdateSale(Sale sale) async {
    final saleMap = sale.toMap();
    final items = saleMap.remove('items');
    // Remove null values so DB defaults (eg. created_at) apply instead of
    // sending explicit null which would violate NOT NULL constraints.
    saleMap.removeWhere((k, v) => v == null);
  try {
    try { developer.log('SalesRemote: upsert sales payload=${saleMap.toString()}', name: 'sales_remote'); } catch(_) {}
    final resp = await client.from('sales').upsert(saleMap).select();
    try { developer.log('SalesRemote: upsert sales resp=${resp.toString()}', name: 'sales_remote'); } catch(_) {}
  } catch (e) {
    try { developer.log('SalesRemote: upsert sales error=$e', name: 'sales_remote', error: e); } catch(_) {}
    rethrow;
  }
    // Upsert items separately
    if (items is List) {
      for (final it in items) {
        final map = Map<String, dynamic>.from(it as Map);
        map['sale_id'] = sale.id;
        // Ensure each sale_item has an id so DB NOT NULL / PRIMARY KEY constraints
        // don't fail. Use a deterministic id pattern if not provided by client.
        if (!map.containsKey('id') || map['id'] == null || map['id'].toString().trim().isEmpty) {
          final pid = map['product_id']?.toString() ?? 'item';
          map['id'] = '${sale.id}_$pid';
        }
        map.removeWhere((k, v) => v == null);
        try {
          try { developer.log('SalesRemote: upsert sale_item payload=${map.toString()}', name: 'sales_remote'); } catch(_) {}
          final r2 = await client.from('sale_items').upsert(map).select();
          try { developer.log('SalesRemote: upsert sale_item resp=${r2.toString()}', name: 'sales_remote'); } catch(_) {}
        } catch (e) {
          try { developer.log('SalesRemote: upsert sale_item error=$e', name: 'sales_remote', error: e); } catch(_) {}
          rethrow;
        }
      }
    }
  }

  Future<void> deleteSale(String id) async {
    await client.from('sale_items').delete().eq('sale_id', id);
    await client.from('sales').delete().eq('id', id);
  }
}
