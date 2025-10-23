import 'inventory_local_data_source.dart';
import '../local/app_database.dart' show AppDatabase, InventoryData;
import 'package:drift/drift.dart';
import '../local/daos.dart';
import 'dart:developer' as developer;

class InventoryLocalDataSourceImpl implements InventoryLocalDataSource {
  final AppDatabase _db;
  late final InventoryDao _dao;
  InventoryLocalDataSourceImpl(this._db) {
    _dao = InventoryDao(_db);
  }

  @override
  Future<void> init() async {
    // Use DAO to ensure tables exist and perform seeding if necessary.
    final _ = _db.schemaVersion;
    return Future.value();
  }

  @override
  Future<List<InventoryData>> getAllInventory() async {
    try {
      return await _dao.getAllInventory();
    } catch (e) {
      developer.log('InventoryLocal: DAO getAllInventory failed, falling back to raw fetch e=$e', name: 'inventory_local', error: e);
      final rows = await _db.customSelect('SELECT id, product_id, warehouse_id, quantity, updated_at FROM inventory').get();
      final List<InventoryData> mapped = [];
      for (final r in rows) {
        try {
          final data = r.data;
          final id = data['id']?.toString() ?? '';
          if (id.isEmpty) continue;
          final productId = data['product_id']?.toString() ?? '';
          final warehouseId = data['warehouse_id']?.toString() ?? '';
          final qtyRaw = data['quantity'];
          final int qty = qtyRaw is int ? qtyRaw : int.tryParse(qtyRaw?.toString() ?? '') ?? 0;
          final updatedAtRaw = data['updated_at'];
          DateTime? updatedAt;
          if (updatedAtRaw is DateTime) {
            updatedAt = updatedAtRaw;
          } else if (updatedAtRaw is String) {
            updatedAt = DateTime.tryParse(updatedAtRaw);
          }
          mapped.add(InventoryData(id: id, productId: productId, warehouseId: warehouseId, quantity: qty, updatedAt: updatedAt));
        } catch (e2) {
          developer.log('InventoryLocal: failed mapping raw row err=$e2', name: 'inventory_local', error: e2);
        }
      }
      return mapped;
    }
  }
  @override
  Future<List<Map<String, dynamic>>> getAllInventoryRaw() async {
    // Use a raw select to avoid Drift mapping which can throw on malformed rows
    final rows = await _db.customSelect('SELECT id, product_id, warehouse_id, quantity, updated_at FROM inventory').get();
    return rows.map((r) => r.data).toList();
  }
  @override
  Future<int> getInventoryQuantity(String productId, String warehouseId) async {
    try {
      final pid = productId.replaceAll("'", "''");
      final wid = warehouseId.replaceAll("'", "''");
      final rows = await _db.customSelect("SELECT quantity FROM inventory WHERE product_id = '$pid' AND warehouse_id = '$wid' LIMIT 1").get();
      if (rows.isEmpty) return 0;
      final q = rows.first.data['quantity'];
      return q is int ? q : int.tryParse(q?.toString() ?? '') ?? 0;
    } catch (e) {
      developer.log('InventoryLocal: getInventoryQuantity error=$e', name: 'inventory_local', error: e);
      return 0;
    }
  }

  @override
  Future<String> upsertInventoryQuantity(String productId, String warehouseId, int quantity) async {
    try {
      // Try find existing row id
      final pid = productId.replaceAll("'", "''");
      final wid = warehouseId.replaceAll("'", "''");
      final rows = await _db.customSelect("SELECT id FROM inventory WHERE product_id = '$pid' AND warehouse_id = '$wid' LIMIT 1").get();
      final nowEpoch = DateTime.now().toUtc().millisecondsSinceEpoch;
      if (rows.isNotEmpty) {
        final existingId = rows.first.data['id']?.toString() ?? '';
        if (existingId.isNotEmpty) {
          await _db.customStatement('UPDATE inventory SET quantity = ?, updated_at = ? WHERE id = ?', [quantity, nowEpoch, existingId]);
          return existingId;
        }
      }
      // Insert new row id
      final insertId = '${DateTime.now().toUtc().millisecondsSinceEpoch}_$pid';
      await _db.customStatement('INSERT OR REPLACE INTO inventory (id, product_id, warehouse_id, quantity, updated_at) VALUES (?, ?, ?, ?, ?)', [insertId, pid, wid, quantity, nowEpoch]);
      return insertId;
    } catch (e) {
      developer.log('InventoryLocal: upsertInventoryQuantity error=$e', name: 'inventory_local', error: e);
      rethrow;
    }
  }
  @override
  Stream<List<InventoryData>> watchAllInventory() => _dao.watchAllInventory();
  @override
  Future<void> insertOrUpdateInventory(Insertable<InventoryData> i) => _dao.insertOrUpdateInventory(i);
  @override
  Future<void> deleteInventory(String id) async {
    try {
  await (_db.delete(_db.inventory)..where((t) => t.id.equals(id))).go();
    } catch (e, st) {
      developer.log('InventoryLocal: delete exception id=$id error=$e', name: 'inventory_local', error: e, stackTrace: st);
      rethrow;
    }
  }
}
