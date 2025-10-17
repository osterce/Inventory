import '../datasources/inventory_local_data_source.dart';
import '../datasources/inventory_remote_data_source.dart';

abstract class InventoryRepository {
  Future<void> init();
}

class InventoryRepositoryImpl implements InventoryRepository {
  final InventoryLocalDataSource local;
  final InventoryRemoteDataSource remote;

  InventoryRepositoryImpl({required this.local, required this.remote});

  @override
  Future<void> init() async {
    await local.init();
    await remote.init();
  }
}
