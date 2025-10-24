import '../datasources/sales_local_data_source.dart';
import '../datasources/inventory_local_data_source.dart' show InventoryLocalDataSource;
import '../datasources/sales_remote_data_source.dart';
import '../sync/sync_service.dart';
import 'package:dartz/dartz.dart';
import '../../error/failure.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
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
      // init error ignored
    }
  }

  @override
  Future<Either<Failure, bool>> createSale(Sale s) async {
    try {
      // creating sale locally
      // validate stock before inserting using local datasource helper
      for (final item in s.items) {
        final available = await inventoryLocal.getInventoryQuantity(item.productId, s.warehouseId);
        if (available < item.quantity) {
          return Left(Failure('Insufficient stock for product ${item.productId}'));
        }
      }

  await local.insertOrUpdateSale(s);
      // Deduct stock locally immediately so a subsequent sync will push the
      // updated quantities to the remote inventory table.
      for (final item in s.items) {
        try {
          final available = await inventoryLocal.getInventoryQuantity(item.productId, s.warehouseId);
          final newQty = (available - item.quantity).clamp(0, 1 << 30);
          await inventoryLocal.upsertInventoryQuantity(item.productId, s.warehouseId, newQty);
        } catch (e) {
          // ignore stock deduction error
        }
      }

      final connRaw = await (connectivity?.checkConnectivity() ?? Future.value(null));
      final connStr = connRaw?.toString().toLowerCase() ?? 'none';
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          await remote.insertOrUpdateSale(s);
          try {
            await syncService?.syncLocalToRemote();
          } catch (e) {
            // ignore sync failure here
          }
        } catch (e) {
          // remote insert failed; will be retried by background sync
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
      try {
        await local.deleteSale(id);
      } catch (e) {
        // ignore local delete error
      }
      try {
        await remote.deleteSale(id);
      } catch (e) {
        // ignore remote delete error
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
