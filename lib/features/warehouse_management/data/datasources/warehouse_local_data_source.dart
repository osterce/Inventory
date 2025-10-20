import '../../../../core/data/local/app_database.dart' show AppDatabase;
import 'warehouse_branch_dao.dart';
import '../../domain/entities/warehouse.dart' as domain;

abstract class WarehouseLocalDataSource {
  Future<List<domain.Warehouse>> getAllWarehouses();
  Stream<List<domain.Warehouse>> watchAllWarehouses();
  Future<void> insertOrUpdateWarehouse(domain.Warehouse wh);
  Future<void> deleteWarehouse(String id);
  Future<List<domain.Warehouse>> getWarehousesByBranch(String branchId);
}

class WarehouseLocalDataSourceImpl implements WarehouseLocalDataSource {
  final AppDatabase db;
  final WarehouseBranchDao branchDao;
  WarehouseLocalDataSourceImpl(this.db, this.branchDao);

  @override
  Future<void> deleteWarehouse(String id) async {
    // Remove any many-to-many mappings for this warehouse, then delete the
    // warehouse row itself.
    try {
      await branchDao.replaceMappingsForWarehouse(id, []);
    } catch (_) {}
    await db.deleteWarehouseRaw(id);
  }

  @override
  Future<List<domain.Warehouse>> getAllWarehouses() async {
    final rows = await db.getAllWarehousesRaw();
    return rows
        .map((r) => domain.Warehouse(
              id: r['id']?.toString() ?? '',
              name: r['name']?.toString() ?? '',
              description: r['description']?.toString(),
              branchId: r['branch_id']?.toString() ?? '',
              isActive: r['is_active'] == null ? true : ((r['is_active'] is int ? (r['is_active'] as int) == 1 : (r['is_active'] == true))),
              createdAt: r['created_at'] != null ? DateTime.tryParse(r['created_at'] as String) : null,
              updatedAt: r['updated_at'] != null ? DateTime.tryParse(r['updated_at'] as String) : null,
            ))
        .toList();
  }

  @override
  Stream<List<domain.Warehouse>> watchAllWarehouses() {
  // Drift stream for raw queries is more involved; provide a one-time fetch
  // to keep implementation simple and avoid generated types. Callers that
  // need streams can use polling or be wired to DB change notifications.
  return Stream.fromFuture(getAllWarehouses());
  }

  @override
  Future<void> insertOrUpdateWarehouse(domain.Warehouse wh) async {
    await db.insertOrUpdateWarehouseRaw({
      'id': wh.id,
      'name': wh.name,
      'description': wh.description,
      'branch_id': wh.branchId,
      'is_active': wh.isActive,
      'created_at': wh.createdAt?.toIso8601String(),
      'updated_at': (wh.updatedAt ?? DateTime.now()).toIso8601String(),
    });
  }

  @override
  Future<List<domain.Warehouse>> getWarehousesByBranch(String branchId) async {
    // Prefer the many-to-many mapping when present; fallback to legacy
    // branch_id column query for backward compatibility.
    final mappedRows = await db.getWarehousesForBranchRaw(branchId);
    if (mappedRows.isNotEmpty) {
      return mappedRows
          .map((r) => domain.Warehouse(
                id: r['id']?.toString() ?? '',
                name: r['name']?.toString() ?? '',
                description: r['description']?.toString(),
                branchId: r['branch_id']?.toString() ?? '',
                isActive: r['is_active'] == null ? true : ((r['is_active'] is int ? (r['is_active'] as int) == 1 : (r['is_active'] == true))),
                createdAt: r['created_at'] != null ? DateTime.tryParse(r['created_at'] as String) : null,
                updatedAt: r['updated_at'] != null ? DateTime.tryParse(r['updated_at'] as String) : null,
              ))
          .toList();
    }
    final rows = await db.getWarehousesByBranchIdRaw(branchId);
    return rows
        .map((r) => domain.Warehouse(
              id: r['id']?.toString() ?? '',
              name: r['name']?.toString() ?? '',
              description: r['description']?.toString(),
              branchId: r['branch_id']?.toString() ?? '',
              isActive: r['is_active'] == null ? true : ((r['is_active'] is int ? (r['is_active'] as int) == 1 : (r['is_active'] == true))),
              createdAt: r['created_at'] != null ? DateTime.tryParse(r['created_at'] as String) : null,
              updatedAt: r['updated_at'] != null ? DateTime.tryParse(r['updated_at'] as String) : null,
            ))
        .toList();
  }
}
