import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/inventory_repository.dart';
import '../../../../core/error/failure.dart';

class DeleteInventory {
  final InventoryRepository repository;
  DeleteInventory(this.repository);

  Future<Either<Failure, bool>> call(String id) async {
    await repository.init();
    return await repository.deleteInventory(id);
  }
}
