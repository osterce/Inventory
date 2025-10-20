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
      await local.insertOrUpdateInventory(InventoryData(id: id, productId: '', warehouseId: '', quantity: 0));
      try {
        await remote.deleteInventory(id);
      } catch (_) {}
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
