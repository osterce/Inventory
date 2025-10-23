// Local data source for inventory (uses Drift DAOs)
import '../local/app_database.dart' show InventoryData;
import 'package:drift/drift.dart';

abstract class InventoryLocalDataSource {
  Future<void> init();
  Future<List<InventoryData>> getAllInventory();
  Stream<List<InventoryData>> watchAllInventory();
  Future<void> insertOrUpdateInventory(Insertable<InventoryData> i);
  Future<void> deleteInventory(String id);
  // Raw fetch that returns untyped maps directly from sqlite rows. Useful for
  // initialization/cleanup where table data might be malformed and Drift's
  // typed mapping would throw.
  Future<List<Map<String, dynamic>>> getAllInventoryRaw();
  // Helper: read available quantity for a product in a specific warehouse.
  Future<int> getInventoryQuantity(String productId, String warehouseId);
  // Helper: upsert inventory quantity for product+warehouse; returns the row id.
  Future<String> upsertInventoryQuantity(String productId, String warehouseId, int quantity);
}

