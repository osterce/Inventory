// Local data source for inventory (uses Drift DAOs)
import '../local/app_database.dart' show InventoryData;
import 'package:drift/drift.dart';

abstract class InventoryLocalDataSource {
  Future<void> init();
  Future<List<InventoryData>> getAllInventory();
  Stream<List<InventoryData>> watchAllInventory();
  Future<void> insertOrUpdateInventory(Insertable<InventoryData> i);
  Future<void> deleteInventory(String id);
}

