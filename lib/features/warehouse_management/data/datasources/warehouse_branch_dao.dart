import '../../../../core/data/local/app_database.dart';

/// Lightweight DAO for managing warehouse <-> branch mappings.
/// Uses raw helpers in AppDatabase to avoid depending on generated Drift types
/// while codegen is pending.
class WarehouseBranchDao {
  final AppDatabase db;

  WarehouseBranchDao({required this.db});

  Future<void> addMapping({required String warehouseId, required String branchId}) async {
    await db.insertOrUpdateWarehouseBranchRaw(warehouseId, branchId);
  }

  Future<void> removeMapping({required String warehouseId, required String branchId}) async {
    await db.deleteWarehouseBranchRaw(warehouseId, branchId);
  }

  Future<List<Map<String, dynamic>>> getBranchesForWarehouse(String warehouseId) async {
    // The DB helper returns branch rows (b.*). Some callers expect a map
    // with a 'branch_id' key (the previous implementation returned raw
    // warehouse_branches rows). Normalize the shape so callers can safely
    // read 'branch_id'. If the row already contains 'branch_id', return it
    // as-is. If it contains 'id' (branch id), convert it to 'branch_id'.
    final rows = await db.getBranchesForWarehouseRaw(warehouseId);
    return rows.map((r) {
      if (r.containsKey('branch_id')) return r;
      if (r.containsKey('id')) {
        // Preserve other branch fields but ensure branch_id exists.
        final mapped = Map<String, dynamic>.from(r);
        mapped['branch_id'] = r['id'];
        return mapped;
      }
      return r;
    }).toList();
  }

  Future<List<Map<String, dynamic>>> getWarehousesForBranch(String branchId) async {
    return await db.getWarehousesForBranchRaw(branchId);
  }

  /// Replace all mappings for a given warehouse with the provided list of
  /// branchIds (transactional).
  Future<void> replaceMappingsForWarehouse(String warehouseId, List<String> branchIds) async {
    await db.transaction(() async {
      // Delete existing
      try {
        final safeId = warehouseId.replaceAll("'", "''");
        await db.customStatement("DELETE FROM warehouse_branches WHERE warehouse_id = '$safeId'");
      } catch (_) {}

      // Insert new
      for (final bid in branchIds) {
        await addMapping(warehouseId: warehouseId, branchId: bid);
      }
    });
  }
}
