import 'package:supabase_flutter/supabase_flutter.dart';
// developer logs removed
import '../local/app_database.dart' show Product;

abstract class ProductsRemoteDataSource {
  Future<Map<String, dynamic>?> createProduct(Product p);
  Future<Map<String, dynamic>?> updateProduct(Product p);
  Future<void> deleteProduct(String id);
  Future<List<Product>> fetchAllProducts();
}

class ProductsRemoteDataSourceImpl implements ProductsRemoteDataSource {
  final SupabaseClient client;
  ProductsRemoteDataSourceImpl(this.client);

  String _tableName() => const String.fromEnvironment('SUPABASE_PRODUCTS_TABLE', defaultValue: 'products');

  @override
  Future<Map<String, dynamic>?> createProduct(Product p) async {
    final table = _tableName();
    try {
      final nowIso = DateTime.now().toIso8601String();
      final payload = {
        'id': p.id,
        'name': p.name,
        'description': p.description,
        'price': p.price,
        'sku': p.sku,
        'is_active': p.isActive,
        'created_at': p.createdAt?.toIso8601String() ?? nowIso,
        'updated_at': p.updatedAt?.toIso8601String() ?? nowIso,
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
      if (data is Map<String, dynamic>) return Map<String, dynamic>.from(data);
      return null;
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<void> deleteProduct(String id) async {
    await client.from(_tableName()).delete().eq('id', id);
  }

  @override
  Future<List<Product>> fetchAllProducts() async {
    final res = await client.from(_tableName()).select();
    final dynamic data = res;
    if (data is! List) return [];
    return data.map<Product>((item) {
      return Product(
        id: item['id'] as String,
        name: (item['name'] as String?) ?? '',
        description: (item['description'] as String?) ?? '',
        price: item['price'] is num ? (item['price'] as num).toDouble() : (item['price'] != null ? double.tryParse(item['price'].toString()) ?? 0.0 : 0.0),
        sku: (item['sku'] as String?) ?? '',
        isActive: item.containsKey('is_active') ? (item['is_active'] as bool) : true,
        createdAt: item['created_at'] != null ? DateTime.tryParse(item['created_at'] as String) : null,
        updatedAt: item['updated_at'] != null ? DateTime.tryParse(item['updated_at'] as String) : null,
      );
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> updateProduct(Product p) async {
    final table = _tableName();
    try {
      final nowIso = DateTime.now().toIso8601String();
      final res = await client.from(table).update({
        'name': p.name,
        'description': p.description,
        'price': p.price,
        'sku': p.sku,
        'is_active': p.isActive,
        'updated_at': nowIso,
      }).eq('id', p.id).select();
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
