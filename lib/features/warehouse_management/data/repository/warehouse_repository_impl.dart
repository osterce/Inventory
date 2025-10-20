import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/warehouse.dart' as domain;
import '../datasources/warehouse_local_data_source.dart';
import '../datasources/warehouse_remote_data_source.dart';
import '../../domain/repositories/warehouse_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;

class WarehouseRepositoryImpl implements WarehouseRepository {
  final WarehouseLocalDataSource local;
  final WarehouseRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;

  WarehouseRepositoryImpl({required this.local, required this.remote, required this.syncService, required this.connectivity});

  @override
  Future<Either<Failure, domain.Warehouse>> createWarehouse(domain.Warehouse warehouse) async {
    try {
      developer.log('warehouse:create - inserting local: ${warehouse.id} ${warehouse.name}', name: 'warehouse_repository');
      await local.insertOrUpdateWarehouse(warehouse);
      developer.log('warehouse:create - local insert complete: ${warehouse.id}', name: 'warehouse_repository');
      final connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      final bool online = !connStr.contains('none');
      developer.log('warehouse:create - connectivity raw: $connRaw ; online=$online', name: 'warehouse_repository');
      if (online) {
        try {
          developer.log('warehouse:create - attempting remote create for id=${warehouse.id}', name: 'warehouse_repository');
          final resp = await remote.createWarehouse(warehouse);
          developer.log('warehouse:create - remote.create returned: ${resp != null ? resp.toString() : 'null'}', name: 'warehouse_repository');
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
              developer.log('warehouse:create - updating local with remote data id=${updated.id}', name: 'warehouse_repository');
              await local.insertOrUpdateWarehouse(updated);
              developer.log('warehouse:create - local updated with remote data id=${updated.id}', name: 'warehouse_repository');
            } catch (_) {}
          }
          developer.log('warehouse:create - calling syncService.syncLocalToRemote()', name: 'warehouse_repository');
          try {
            await syncService.syncLocalToRemote();
            developer.log('warehouse:create - syncService.syncLocalToRemote completed', name: 'warehouse_repository');
          } catch (e, st) {
            developer.log('warehouse:create - syncService.syncLocalToRemote failed: $e', name: 'warehouse_repository', error: e, stackTrace: st);
          }
        } catch (e) {
          developer.log('warehouse:create - remote.createWarehouse exception: $e', name: 'warehouse_repository', error: e);
          // remote create failed, keep local row for later sync
        }
      }
      return Right(warehouse);
    } catch (e) {
      developer.log('warehouse:create - unexpected exception: $e', name: 'warehouse_repository', error: e);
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
          final resp = await remote.updateWarehouse(warehouse);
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
