import '../datasources/sales_local_data_source.dart';
import '../datasources/inventory_local_data_source.dart' show InventoryLocalDataSource;
import '../datasources/sales_remote_data_source.dart';
import '../sync/sync_service.dart';
import 'package:dartz/dartz.dart';
import '../../error/failure.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;
import '../../domain/entities/sale.dart';

abstract class SalesRepository {
  Future<void> init();
  Future<Either<Failure, bool>> createSale(Sale s);
  Future<Either<Failure, List<Sale>>> getAllSales();
  Future<Either<Failure, bool>> updateSale(Sale s);
  Future<Either<Failure, bool>> deleteSale(String id);
}

class SalesRepositoryImpl implements SalesRepository {
  final SalesLocalDataSource local;
  final InventoryLocalDataSource inventoryLocal;
  final SalesRemoteDataSource remote;
  final SyncService? syncService;
  final Connectivity? connectivity;

  SalesRepositoryImpl({required this.local, required this.remote, required this.inventoryLocal, this.syncService, this.connectivity});

  @override
  Future<void> init() async {
    try {
      // allow local/remote to prepare (if needed)
    } catch (e) {
      developer.log('sales_repository:init error $e', name: 'sales_repository', error: e);
    }
  }

  @override
  Future<Either<Failure, bool>> createSale(Sale s) async {
    try {
      developer.log('sales:create - inserting local: ${s.id}', name: 'sales_repository');
      // validate stock before inserting using local datasource helper
      for (final item in s.items) {
        final available = await inventoryLocal.getInventoryQuantity(item.productId, s.warehouseId);
        if (available < item.quantity) {
          return Left(Failure('Insufficient stock for product ${item.productId}'));
        }
      }

  await local.insertOrUpdateSale(s);
  try { developer.log('sales_repository: local sale row inserted id=${s.id} payload=${s.toMap().toString()}', name: 'sales_repository'); } catch (_) {}
      // Deduct stock locally immediately so a subsequent sync will push the
      // updated quantities to the remote inventory table.
      for (final item in s.items) {
        try {
          final available = await inventoryLocal.getInventoryQuantity(item.productId, s.warehouseId);
          developer.log('sales_repository: available before deduction for product=${item.productId} = $available', name: 'sales_repository');
          final newQty = (available - item.quantity).clamp(0, 1 << 30);
          final rowId = await inventoryLocal.upsertInventoryQuantity(item.productId, s.warehouseId, newQty);
          developer.log('sales_repository: updated existing inventory id=$rowId for product=${item.productId} newQty=$newQty', name: 'sales_repository');
        } catch (e) {
          developer.log('sales_repository: stock deduction failed $e', name: 'sales_repository', error: e);
        }
      }

      final connRaw = await (connectivity?.checkConnectivity() ?? Future.value(null));
      final connStr = connRaw?.toString().toLowerCase() ?? 'none';
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          try { developer.log('sales_repository: attempting remote insert for id=${s.id} payload=${s.toMap().toString()}', name: 'sales_repository'); } catch (_) {}
          await remote.insertOrUpdateSale(s);
          try { developer.log('sales_repository: remote insert succeeded id=${s.id}', name: 'sales_repository'); } catch (_) {}
          try {
            await syncService?.syncLocalToRemote();
          } catch (e) {
            developer.log('sales_repository: syncLocalToRemote after sale insert failed $e', name: 'sales_repository', error: e);
          }
        } catch (e) {
          developer.log('sales_repository: remote insert failed $e', name: 'sales_repository', error: e);
          try { developer.log('sales_repository: sale will remain local and be retried by syncService for id=${s.id}', name: 'sales_repository'); } catch (_) {}
        }
      }

      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<Sale>>> getAllSales() async {
    try {
      final data = await local.getAllSales();
      return Right(data);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> updateSale(Sale s) async {
    try {
      await local.insertOrUpdateSale(s);
      try {
        await remote.insertOrUpdateSale(s);
      } catch (_) {}
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> deleteSale(String id) async {
    try {
      developer.log('sales_repository: delete start id=$id', name: 'sales_repository');
      try {
        await local.deleteSale(id);
      } catch (e, st) {
        developer.log('sales_repository: local delete failed id=$id error=$e', name: 'sales_repository', error: e, stackTrace: st);
      }
      try {
        await remote.deleteSale(id);
      } catch (e, st) {
        developer.log('sales_repository: remote delete failed id=$id error=$e', name: 'sales_repository', error: e, stackTrace: st);
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
