import '../local/app_database.dart' show InventoryData;

// Remote data source interface for inventory (Supabase)
abstract class InventoryRemoteDataSource {
  Future<void> init();
  Future<Map<String, dynamic>?> createInventory(InventoryData i);
  Future<Map<String, dynamic>?> updateInventory(InventoryData i);
  Future<void> deleteInventory(String id);
  Future<List<InventoryData>> fetchAllInventory();
}
