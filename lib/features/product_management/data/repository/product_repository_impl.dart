import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/repositories/product_repository.dart';
import '../../../../core/data/datasources/products_local_data_source.dart';
import '../../../../core/data/datasources/products_remote_data_source.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;

class ProductRepositoryImpl implements ProductRepository {
  final ProductsLocalDataSource local;
  final ProductsRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;

  ProductRepositoryImpl({required this.local, required this.remote, required this.syncService, required this.connectivity});

  @override
  Future<void> init() async {
    // no-op for now
  }

  Future<Either<Failure, bool>> createProduct(dynamic p) async {
    try {
      developer.log('product:create - inserting local: ${p.id} ${p.name}', name: 'product_repository');
      await local.insertOrUpdateProduct(p);
      final connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          final resp = await remote.createProduct(p);
          if (resp != null) {
            try {
              await local.insertOrUpdateProduct({
                'id': resp['id'],
                'name': resp['name'],
              } as dynamic);
            } catch (_) {}
          }
          try {
            await syncService.syncLocalToRemote();
          } catch (e, st) {
            developer.log('product:create - sync failed: $e', name: 'product_repository', error: e, stackTrace: st);
          }
        } catch (e) {
          developer.log('product:create - remote exception: $e', name: 'product_repository', error: e);
        }
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
