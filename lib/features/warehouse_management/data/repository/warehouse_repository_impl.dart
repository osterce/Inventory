import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/warehouse.dart' as domain;
import '../datasources/warehouse_local_data_source.dart';
import '../datasources/warehouse_remote_data_source.dart';
import '../../domain/repositories/warehouse_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
// developer logs removed
import 'package:get_it/get_it.dart';
import '../datasources/warehouse_branch_dao.dart';

class WarehouseRepositoryImpl implements WarehouseRepository {
  final WarehouseLocalDataSource local;
  final WarehouseRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;
  final WarehouseBranchDao branchDao;

  // Constructor: accepts dependencies or resolves them from GetIt if not provided.
  WarehouseRepositoryImpl({
    WarehouseLocalDataSource? local,
    WarehouseRemoteDataSource? remote,
    SyncService? syncService,
    Connectivity? connectivity,
    WarehouseBranchDao? branchDao,
  })  : local = local ?? GetIt.instance.get<WarehouseLocalDataSource>(),
        remote = remote ?? GetIt.instance.get<WarehouseRemoteDataSource>(),
        syncService = syncService ?? GetIt.instance.get<SyncService>(),
        connectivity = connectivity ?? GetIt.instance.get<Connectivity>(),
        branchDao = branchDao ?? GetIt.instance.get<WarehouseBranchDao>();

  @override
  Future<Either<Failure, domain.Warehouse>> createWarehouse(domain.Warehouse warehouse) async {
    try {
  await local.insertOrUpdateWarehouse(warehouse);
      final connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      final bool online = !connStr.contains('none');
  // connectivity: $connRaw ; online=$online
      if (online) {
        try {
          // attempting remote create
          // collect branch mappings for this warehouse to pass to remote
          List<String> branchIds = [warehouse.branchId];
          try {
            final mapped = await branchDao.getBranchesForWarehouse(warehouse.id);
            if (mapped.isNotEmpty) {
              branchIds = mapped.map((m) => m['branch_id']?.toString() ?? '').where((s) => s.isNotEmpty).toList();
            }
          } catch (_) {}
          final resp = await remote.createWarehouse(warehouse, branchIds: branchIds);
          if (resp != null) {
            try {
              final createdAt = resp.containsKey('created_at') && resp['created_at'] != null
                  ? DateTime.tryParse(resp['created_at'] as String)
                  : null;
              final updatedAt = resp.containsKey('updated_at') && resp['updated_at'] != null
                  ? DateTime.tryParse(resp['updated_at'] as String)
                  : null;
              final remoteId = resp['id']?.toString();
              final updated = domain.Warehouse(
                id: remoteId ?? warehouse.id,
                name: warehouse.name,
                description: warehouse.description,
                branchId: warehouse.branchId,
                isActive: warehouse.isActive,
                createdAt: createdAt ?? warehouse.createdAt,
                updatedAt: updatedAt ?? warehouse.updatedAt,
              );
              await local.insertOrUpdateWarehouse(updated);
              // If remote returned branch_ids mapping, persist them locally
              try {
                if (resp.containsKey('branch_ids') && resp['branch_ids'] is List) {
                  final remoteBranchIds = (resp['branch_ids'] as List).map((e) => e?.toString() ?? '').where((s) => s.isNotEmpty).toList();
                  await branchDao.replaceMappingsForWarehouse(updated.id, remoteBranchIds);
                }
              } catch (_) {}
              // local updated with remote data
              // If the remote assigned a different ID than the local one we
              // used (e.g., local used a timestamp-based temp id), migrate any
              // mappings from the temp id to the remote id.
              try {
                final remoteIdStr = resp['id']?.toString();
                if (remoteIdStr != null && remoteIdStr.isNotEmpty && remoteIdStr != warehouse.id) {
                  // Move mappings from warehouse.id -> remoteIdStr
                  final existing = await branchDao.getBranchesForWarehouse(warehouse.id);
                  final branchIds = existing.map((m) => m['branch_id']?.toString() ?? '').where((s) => s.isNotEmpty).toList();
                  if (branchIds.isNotEmpty) {
                    // Delete old mappings and insert under new id
                    await branchDao.replaceMappingsForWarehouse(remoteIdStr, branchIds);
                    // Remove mappings under the temp id
                    for (final bid in branchIds) {
                      try {
                        await branchDao.removeMapping(warehouseId: warehouse.id, branchId: bid);
                      } catch (_) {}
                    }
                  }
                }
              } catch (_) {}
            } catch (_) {}
          }
          try {
            await syncService.syncLocalToRemote();
          } catch (e) {
            // sync failed
          }
        } catch (e) {
          // remote create failed, keep local row for later sync
          // remote create failed, keep local row for later sync
        }
      }
      return Right(warehouse);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> deleteWarehouse(String id) async {
    try {
      await local.deleteWarehouse(id);
      final connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          await remote.deleteWarehouse(id);
          await syncService.syncLocalToRemote();
        } catch (_) {}
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<domain.Warehouse>>> getWarehouses({String? branchId}) async {
    try {
      if (branchId == null) {
        final ws = await local.getAllWarehouses();
        return Right(ws);
      } else {
        final ws = await local.getWarehousesByBranch(branchId);
        return Right(ws);
      }
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, domain.Warehouse>> updateWarehouse(domain.Warehouse warehouse) async {
    try {
      await local.insertOrUpdateWarehouse(warehouse);
      final connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          // collect branch mappings and pass to remote update
          List<String> branchIds = [warehouse.branchId];
          try {
            final mapped = await branchDao.getBranchesForWarehouse(warehouse.id);
            if (mapped.isNotEmpty) {
              branchIds = mapped.map((m) => m['branch_id']?.toString() ?? '').where((s) => s.isNotEmpty).toList();
            }
          } catch (_) {}
          final resp = await remote.updateWarehouse(warehouse, branchIds: branchIds);
          if (resp != null) {
            try {
              final updatedAt = resp.containsKey('updated_at') && resp['updated_at'] != null
                  ? DateTime.tryParse(resp['updated_at'] as String)
                  : warehouse.updatedAt;
              final updated = domain.Warehouse(
                id: resp['id']?.toString() ?? warehouse.id,
                name: warehouse.name,
                description: warehouse.description,
                branchId: warehouse.branchId,
                isActive: warehouse.isActive,
                createdAt: warehouse.createdAt,
                updatedAt: updatedAt,
              );
              await local.insertOrUpdateWarehouse(updated);
              // Update local mappings if remote provides branch_ids
              try {
                if (resp.containsKey('branch_ids') && resp['branch_ids'] is List) {
                  final remoteBranchIds = (resp['branch_ids'] as List).map((e) => e?.toString() ?? '').where((s) => s.isNotEmpty).toList();
                  await branchDao.replaceMappingsForWarehouse(updated.id, remoteBranchIds);
                }
              } catch (_) {}
            } catch (_) {}
          }
          await syncService.syncLocalToRemote();
        } catch (_) {}
      }
      return Right(warehouse);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
