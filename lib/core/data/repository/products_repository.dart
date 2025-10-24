import '../datasources/products_local_data_source.dart';
import '../datasources/products_remote_data_source.dart';
import '../sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../../error/failure.dart';
import 'package:dartz/dartz.dart';

abstract class ProductsRepository {
  Future<void> init();
  Future<Either<dynamic, bool>> createProduct(dynamic p);
  Future<Either<dynamic, List<dynamic>>> getAllProducts();
  Future<Either<dynamic, bool>> updateProduct(dynamic p);
  Future<Either<dynamic, bool>> deleteProduct(String id);
}

class ProductsRepositoryImpl implements ProductsRepository {
  final ProductsLocalDataSource local;
  final ProductsRemoteDataSource remote;
  final SyncService? syncService;
  final Connectivity? connectivity;

  ProductsRepositoryImpl({required this.local, required this.remote, this.syncService, this.connectivity});

  @override
  Future<void> init() async {
    await Future.value();
  }

  @override
  Future<Either<Failure, bool>> createProduct(dynamic p) async {
    try {
      await local.insertOrUpdateProduct(p);
      final connRaw = await (connectivity?.checkConnectivity() ?? Future.value(null));
      final connStr = connRaw?.toString().toLowerCase() ?? 'none';
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          final resp = await remote.createProduct(p);
          if (resp != null) {
            try {
              await local.insertOrUpdateProduct({
                'id': resp['id'],
                'name': resp['name'],
                'description': resp['description'],
                'price': resp['price'],
                'sku': resp['sku'],
                'is_active': resp['is_active'],
                'created_at': resp['created_at'],
                'updated_at': resp['updated_at'],
              } as dynamic);
            } catch (_) {}
          }
          try {
            await syncService?.syncLocalToRemote();
          } catch (e) {
            // sync failed
          }
        } catch (e) {
          // remote exception ignored
        }
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<dynamic>>> getAllProducts() async {
    try {
      final ps = await local.getAllProducts();
      return Right(ps);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> updateProduct(dynamic p) async {
    try {
      await local.insertOrUpdateProduct(p);
      final connRaw = await (connectivity?.checkConnectivity() ?? Future.value(null));
      final connStr = connRaw?.toString().toLowerCase() ?? 'none';
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          final resp = await remote.updateProduct(p);
          if (resp != null) {
            try {
              await local.insertOrUpdateProduct({
                'id': resp['id'],
                'name': resp['name'],
                'description': resp['description'],
                'price': resp['price'],
                'sku': resp['sku'],
                'is_active': resp['is_active'],
                'created_at': resp['created_at'],
                'updated_at': resp['updated_at'],
              } as dynamic);
            } catch (_) {}
          }
          try {
            await syncService?.syncLocalToRemote();
          } catch (_) {}
        } catch (e) {
          // remote exception ignored
        }
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> deleteProduct(String id) async {
    try {
      await local.deleteProduct(id);
      try {
        await remote.deleteProduct(id);
      } catch (_) {}
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
