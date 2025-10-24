// Import trimmed to only required libs

import '../../domain/entities/sale.dart';
import '../local/app_database.dart';

/// Local datasource for sales using Drift
class SalesLocalDataSource {
  final AppDatabase db;
  SalesLocalDataSource(this.db);

  Future<List<Sale>> getAllSales() async {
    final rows = await db.customSelect('SELECT * FROM sales ORDER BY created_at DESC').get();
    final List<Sale> out = [];
    for (final r in rows) {
      final data = Map<String, dynamic>.from(r.data);
      // load items for this sale
      try {
        final sid = (data['id']?.toString() ?? '').replaceAll("'", "''");
        final itemsRows = await db.customSelect("SELECT product_id, quantity, price FROM sale_items WHERE sale_id = '$sid'").get();
        final items = itemsRows.map((ir) => {'product_id': ir.data['product_id'], 'quantity': ir.data['quantity'], 'price': ir.data['price']}).toList();
        data['items'] = items;
      } catch (_) {
        data['items'] = [];
      }
      out.add(Sale.fromMap(data));
    }
    return out;
  }

  Future<Sale?> getSaleById(String id) async {
    final sid = id.replaceAll("'", "''");
    final rows = await db.customSelect("SELECT * FROM sales WHERE id = '$sid'").get();
    if (rows.isEmpty) return null;
    final data = Map<String, dynamic>.from(rows.first.data);
    try {
      final itemsRows = await db.customSelect("SELECT product_id, quantity, price FROM sale_items WHERE sale_id = '$sid'").get();
      final items = itemsRows.map((ir) => {'product_id': ir.data['product_id'], 'quantity': ir.data['quantity'], 'price': ir.data['price']}).toList();
      data['items'] = items;
    } catch (_) {
      data['items'] = [];
    }
    return Sale.fromMap(data);
  }

  Future<void> insertOrUpdateSale(Sale sale) async {
    final map = sale.toMap();
    final id = (map['id'] as String).replaceAll("'", "''");
    final total = map['total'] ?? 0;
    final status = (map['status'] as String?)?.replaceAll("'", "''") ?? 'draft';
    final createdAt = (map['created_at'] as String?) != null ? "'${(map['created_at'] as String).replaceAll("'", "''")}'" : 'NULL';
    final updatedAt = (map['updated_at'] as String?) != null ? "'${(map['updated_at'] as String).replaceAll("'", "''")}'" : 'NULL';
    final userId = (map['user_id'] as String).replaceAll("'", "''");
    final branchId = (map['branch_id'] as String).replaceAll("'", "''");
    final warehouseId = (map['warehouse_id'] as String).replaceAll("'", "''");

  final paymentMethod = (map['payment_method'] as String?)?.replaceAll("'", "''") ?? (map['paymentMethod'] as String?)?.replaceAll("'", "''");
  final paymentSql = paymentMethod != null ? "'$paymentMethod'" : 'NULL';

  final sql = "INSERT OR REPLACE INTO sales (id, user_id, branch_id, warehouse_id, total, status, payment_method, created_at, updated_at) VALUES ('$id', '$userId', '$branchId', '$warehouseId', $total, '$status', $paymentSql, $createdAt, $updatedAt);";
    try {
      await db.customStatement(sql);
      // Insert items
      await db.customStatement("DELETE FROM sale_items WHERE sale_id = '$id'");
      for (final item in sale.items) {
        final pid = (item.productId).replaceAll("'", "''");
        final qty = item.quantity;
        final price = item.price;
        final itemSql = "INSERT OR REPLACE INTO sale_items (sale_id, product_id, quantity, price) VALUES ('$id', '$pid', $qty, $price);";
        try {
          await db.customStatement(itemSql);
        } catch (e) {
          // ignore item insert error
        }
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteSale(String id) async {
    final sid = id.replaceAll("'", "''");
    try {
      await db.customStatement("DELETE FROM sale_items WHERE sale_id = '$sid'");
      await db.customStatement("DELETE FROM sales WHERE id = '$sid'");
    } catch (_) {}
  }
}
