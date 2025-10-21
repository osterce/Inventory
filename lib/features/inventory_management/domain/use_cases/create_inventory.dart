import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/inventory_repository.dart';
import '../../../../core/error/failure.dart';

class CreateInventory {
  final InventoryRepository repository;
  CreateInventory(this.repository);

  Future<Either<Failure, bool>> call(dynamic i) async {
    await repository.init();
    try {
      final pid = (i is Map) ? (i['product_id'] ?? i['productId'] ?? '') : (i.productId ?? '');
      final wid = (i is Map) ? (i['warehouse_id'] ?? i['warehouseId'] ?? '') : (i.warehouseId ?? '');
      if (pid == null || pid.toString().isEmpty || wid == null || wid.toString().isEmpty) {
        return Left(Failure('product_id and warehouse_id are required'));
      }
    } catch (_) {}
    return await repository.createInventory(i);
  }
}
