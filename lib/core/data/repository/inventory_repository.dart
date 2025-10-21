import '../datasources/inventory_local_data_source.dart';
import '../datasources/inventory_remote_data_source.dart';
import '../sync/sync_service.dart';
import 'package:dartz/dartz.dart';
import '../../error/failure.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;
import '../local/app_database.dart' show InventoryData;

abstract class InventoryRepository {
  Future<void> init();
  Future<Either<Failure, bool>> createInventory(InventoryData i);
  Future<Either<Failure, List<InventoryData>>> getAllInventory();
  Future<Either<Failure, bool>> updateInventory(InventoryData i);
  Future<Either<Failure, bool>> deleteInventory(String id);
}

class InventoryRepositoryImpl implements InventoryRepository {
  final InventoryLocalDataSource local;
  final InventoryRemoteDataSource remote;
  final SyncService? syncService;
  final Connectivity? connectivity;

  InventoryRepositoryImpl({required this.local, required this.remote, this.syncService, this.connectivity});

  @override
  Future<void> init() async {
    await local.init();
    await remote.init();
    // Cleanup orphan inventory rows (created by previous buggy flows that inserted empty rows)
    try {
      final all = await local.getAllInventory();
      for (final row in all) {
        if (row.productId.isEmpty || row.warehouseId.isEmpty) {
          try {
            await local.deleteInventory(row.id);
          } catch (_) {}
        }
      }
    } catch (e) {
      developer.log('inventory_repository: cleanup error $e', name: 'inventory_repository', error: e);
    }
  }

  @override
  Future<Either<Failure, bool>> createInventory(InventoryData i) async {
    try {
  developer.log('inventory:create - inserting local: ${i.id}', name: 'inventory_repository');
      await local.insertOrUpdateInventory(i);
      final connRaw = await (connectivity?.checkConnectivity() ?? Future.value(null));
      final connStr = connRaw?.toString().toLowerCase() ?? 'none';
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          await remote.createInventory(i);
          try {
            await syncService?.syncLocalToRemote();
          } catch (_) {}
        } catch (_) {}
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<InventoryData>>> getAllInventory() async {
    try {
      final inv = await local.getAllInventory();
      return Right(inv);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> updateInventory(InventoryData i) async {
    try {
      await local.insertOrUpdateInventory(i);
      try {
        await remote.updateInventory(i);
      } catch (_) {}
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> deleteInventory(String id) async {
    try {
      developer.log('inventory_repository: delete start id=$id', name: 'inventory_repository');
      // Delete locally first
      try {
        await local.deleteInventory(id);
        developer.log('inventory_repository: local delete succeeded id=$id', name: 'inventory_repository');
      } catch (e, st) {
        developer.log('inventory_repository: local delete failed id=$id error=$e', name: 'inventory_repository', error: e, stackTrace: st);
        // proceed to try remote delete as fallback
      }
      // Then try remote delete
      try {
        await remote.deleteInventory(id);
        developer.log('inventory_repository: remote delete requested id=$id', name: 'inventory_repository');
      } catch (e, st) {
        developer.log('inventory_repository: remote delete failed id=$id error=$e', name: 'inventory_repository', error: e, stackTrace: st);
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
